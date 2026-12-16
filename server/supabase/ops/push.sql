-- 우편 도착 푸시 (2026-12-15, docs/systems/push.md) — 2026-12-16 운영 서버(cattris)에 실행했다(pg_net 확장 + Vault 두 값 포함).
-- 실행 전 준비: ① Edge Function `push-mail` 배포 + 시크릿(FCM_SERVICE_ACCOUNT, PUSH_HOOK_SECRET)
--               ② Vault 에 같은 PUSH_HOOK_SECRET 과 함수 주소를 넣는다(아래 0절).
-- 여러 번 돌려도 안전하다. 데이터를 지우지 않는다.
--
-- 흐름: 우편 행이 생긴다(mail · rewards insert) → 문장 단위 트리거가 받을 사람 목록을 모아
--       pg_net 으로 Edge Function 을 한 번 부른다 → 함수가 push_tokens 를 읽어 FCM HTTP v1 로 보낸다.
--       트리거는 기다리지 않는다(pg_net 은 비동기) — 우편 발송·주간 정산이 푸시 때문에 느려지거나 실패하지 않는다.

-- 0) 준비물 (SQL Editor 에서 한 번, 값은 원더가 넣는다 — 저장소에 적지 않는다)
-- create extension if not exists pg_net with schema extensions;
-- select vault.create_secret('<무작위 긴 문자열>', 'push_hook_secret');
-- select vault.create_secret('https://snwhurmwwthfydtsvyaf.supabase.co/functions/v1/push-mail', 'push_hook_url');

-- 1) 표: 기기 푸시 토큰 -------------------------------------------------------------------
create table if not exists public.push_tokens (
	token      text primary key,                 -- FCM 등록 토큰 (기기·앱 설치마다 하나)
	user_id    uuid not null references auth.users(id) on delete cascade,
	platform   text not null default 'android',  -- android · ios
	lang       text not null default 'ko',       -- 앱 언어 (알림 문구를 고른다)
	enabled    boolean not null default true,    -- 설정 > 알림 끄기면 false
	updated_at timestamptz not null default now()
);
create index if not exists push_tokens_user_idx on public.push_tokens (user_id) where enabled;
alter table public.push_tokens enable row level security;  -- 정책 없음: 앱은 아래 함수로만 쓴다

-- 2) 앱이 부르는 함수 — 토큰 올리기 (같은 토큰이 다른 계정으로 오면 주인을 바꾼다: 기기에서 계정을 바꾼 경우)
create or replace function public.push_register(p_token text, p_platform text, p_lang text, p_on boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
	if auth.uid() is null or p_token is null or length(p_token) < 20 or length(p_token) > 4096 then
		return;
	end if;
	insert into public.push_tokens (token, user_id, platform, lang, enabled, updated_at)
	values (p_token, auth.uid(),
		case when p_platform = 'ios' then 'ios' else 'android' end,
		left(coalesce(p_lang, 'ko'), 8), coalesce(p_on, true), now())
	on conflict (token) do update
		set user_id = excluded.user_id, platform = excluded.platform, lang = excluded.lang,
			enabled = excluded.enabled, updated_at = now();
end $$;
revoke all on function public.push_register(text, text, text, boolean) from public, anon;
grant execute on function public.push_register(text, text, text, boolean) to authenticated;

-- 3) Edge Function 부르기 (공통) ---------------------------------------------------------
-- p_users: 받을 계정 목록(개인 우편·랭킹 보상), p_broadcast: 전체 우편이면 true(함수가 켜진 토큰 전부에 보낸다)
create or replace function public.push_mail_notify(p_users uuid[], p_broadcast boolean, p_kind text)
returns void language plpgsql security definer set search_path = public as $$
declare v_url text; v_secret text;
begin
	select decrypted_secret into v_url from vault.decrypted_secrets where name = 'push_hook_url';
	select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_hook_secret';
	if v_url is null or v_secret is null then
		return;  -- 아직 준비 전이면 조용히 건너뛴다 (우편은 그대로 간다)
	end if;
	if not p_broadcast and coalesce(array_length(p_users, 1), 0) = 0 then
		return;
	end if;
	perform net.http_post(
		url := v_url,
		headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', v_secret),
		body := jsonb_build_object('users', to_jsonb(coalesce(p_users, '{}'::uuid[])),
			'broadcast', p_broadcast, 'kind', p_kind),
		timeout_milliseconds := 5000);
exception when others then
	return;  -- 푸시 실패가 우편 insert 를 되돌리지 않게
end $$;
revoke all on function public.push_mail_notify(uuid[], boolean, text) from public, anon, authenticated;

-- 4) 트리거: 운영 우편 (개인 = user_id, 전체 = user_id null) ------------------------------------
create or replace function public.push_on_mail()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_users uuid[]; v_all boolean; v_kind text;
begin
	-- 새 주 트로피 조정 우편(battle_week_drop, 보낸 이 '트로피 등급', 첨부 없음)은 알리지 않는다 — 매주 많은 계정에 한꺼번에 가는 안내라서.
	select array_agg(distinct user_id) filter (where user_id is not null),
		bool_or(user_id is null),
		case when bool_or(attach <> '{}'::jsonb) then 'mail' else 'notice' end
	into v_users, v_all, v_kind from new_rows where sender <> '트로피 등급';
	if coalesce(v_all, false) then
		perform public.push_mail_notify(null, true, v_kind);
	end if;
	if coalesce(array_length(v_users, 1), 0) > 0 then
		perform public.push_mail_notify(v_users, false, v_kind);
	end if;
	return null;
end $$;
drop trigger if exists push_on_mail on public.mail;
create trigger push_on_mail after insert on public.mail
	referencing new table as new_rows for each statement execute function public.push_on_mail();

-- 5) 트리거: 주간 랭킹 보상 (cron 정산이 한 번에 여러 행) ---------------------------------------
create or replace function public.push_on_reward()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_users uuid[];
begin
	select array_agg(distinct user_id) into v_users from new_rows where claimed_at is null;
	perform public.push_mail_notify(v_users, false, 'reward');
	return null;
end $$;
drop trigger if exists push_on_reward on public.rewards;
create trigger push_on_reward after insert on public.rewards
	referencing new table as new_rows for each statement execute function public.push_on_reward();

-- 확인
-- select count(*), count(*) filter (where enabled) from public.push_tokens;
-- select * from net._http_response order by created desc limit 10;  -- 함수 호출 결과
