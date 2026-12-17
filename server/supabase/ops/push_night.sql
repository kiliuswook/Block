-- 순위 보상 알림을 밤에 보내지 않기 (2026-12-17 원더 코드리뷰 "모두 진행해줘", docs/systems/push.md 3.2절).
-- ops/push.sql 뒤에 돌린다(push_on_reward 를 덮어쓴다). 여러 번 돌려도 된다. 지우는 데이터 없음.
--
-- 예전: 주간(2주) 정산 cron 이 월요일 00:05~ KST 에 rewards 행을 넣는 순간 push_on_reward 가 바로 알림을 보냈다.
-- 지금: 한국 시간 21시~8시(정보통신망법 제50조 야간 시간, 앱의 행동력 알림과 같은 시간대 ⚠)에 생긴 보상 알림은
--       push_pending 에 받을 계정 목록만 적어 두고, 매일 09:00 KST cron(cattris-push-morning)이 보낸다.
--       보낼 때 이미 보상을 받은 계정(rewards.claimed_at 이 다 찬 계정)은 뺀다. 3일 넘게 못 보낸 줄은 보내지 않고 닫는다.
-- 운영 우편(push_on_mail)은 운영자가 시각을 고르므로 그대로 바로 보낸다.

-- 1) 보류 표 — 앱은 읽지도 쓰지도 않는다(RLS 켜고 정책 없음)
create table if not exists public.push_pending (
	id         bigserial primary key,
	users      uuid[] not null,
	kind       text not null,
	created_at timestamptz not null default now(),
	sent_at    timestamptz            -- 보냈거나 닫은 시각 (지우지 않는다)
);
create index if not exists push_pending_open on public.push_pending (id) where sent_at is null;
alter table public.push_pending enable row level security;

-- 2) 지금이 알림을 보내지 않는 밤인가 (KST 21:00 ~ 08:00)
create or replace function public.push_quiet_now(ts timestamptz default now())
returns boolean language sql stable as $$
	select extract(hour from ts at time zone 'Asia/Seoul') >= 21
		or extract(hour from ts at time zone 'Asia/Seoul') < 8;
$$;

-- 3) 트리거: 주간 랭킹 보상 — 밤이면 보류, 낮이면 바로
create or replace function public.push_on_reward()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_users uuid[];
begin
	select array_agg(distinct user_id) into v_users from new_rows where claimed_at is null;
	if coalesce(array_length(v_users, 1), 0) = 0 then
		return null;
	end if;
	if public.push_quiet_now() then
		insert into public.push_pending (users, kind) values (v_users, 'reward');
	else
		perform public.push_mail_notify(v_users, false, 'reward');
	end if;
	return null;
exception when others then
	return null;  -- 알림 문제가 보상 insert(정산)를 되돌리지 않게
end $$;
drop trigger if exists push_on_reward on public.rewards;
create trigger push_on_reward after insert on public.rewards
	referencing new table as new_rows for each statement execute function public.push_on_reward();

-- 4) 보류한 알림 보내기 — cron 이 아침에 부른다. 보낸 줄 수.
create or replace function public.push_send_pending()
returns int language plpgsql security definer set search_path = public as $$
declare
	r  record;
	v  uuid[];
	n  int := 0;
begin
	if public.push_quiet_now() then
		return 0;
	end if;
	for r in select * from public.push_pending where sent_at is null order by id for update skip locked loop
		if r.created_at > now() - interval '3 days' then
			select array_agg(u) into v from unnest(r.users) u
				where exists (select 1 from public.rewards w where w.user_id = u and w.claimed_at is null);
			if coalesce(array_length(v, 1), 0) > 0 then
				perform public.push_mail_notify(v, false, r.kind);
				n := n + 1;
			end if;
		end if;
		update public.push_pending set sent_at = now() where id = r.id;
	end loop;
	return n;
end $$;
revoke all on function public.push_send_pending() from public, anon, authenticated;

-- 5) 매일 09:00 KST (= 00:00 UTC)
select cron.unschedule('cattris-push-morning') where exists (select 1 from cron.job where jobname = 'cattris-push-morning');
select cron.schedule('cattris-push-morning', '0 0 * * *', $$ select public.push_send_pending() $$);

-- 확인: 밤 판정(월 00:05 KST 참 · 09:00 거짓 · 20:59 거짓 · 21:00 참) · cron · 트리거
select public.push_quiet_now('2026-12-28 00:05:00+09') q0005, public.push_quiet_now('2026-12-28 09:00:00+09') q0900,
	public.push_quiet_now('2026-12-28 20:59:00+09') q2059, public.push_quiet_now('2026-12-28 21:00:00+09') q2100,
	(select schedule from cron.job where jobname = 'cattris-push-morning') morning_cron,
	(select count(*) from pg_trigger where tgname = 'push_on_reward') reward_trigger,
	(select count(*) from public.push_pending where sent_at is null) pending_now;
