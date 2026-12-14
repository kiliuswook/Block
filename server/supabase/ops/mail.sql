-- 우편함 (2026-12-14, docs/systems/mail.md) — 운영 서버(cattris)에 SQL Editor 로 한 번 실행. 여러 번 돌려도 안전하다.
-- schema.sql 맨 끝 "우편함" 절과 같은 내용이다.
--
-- 우편 두 갈래:
--   ① mail 표 — 운영 우편. user_id 가 있으면 개인 우편, null 이면 전체 우편(보낸 시각 전에 가입한 계정만,
--      new_users = true 면 뒤에 가입한 계정도). 받음 표시는 mail_box(우편 × 사람).
--   ② rewards 표 — 주간 랭킹 정산 보상(cron 이 이미 만드는 행). 우편함이 따로 복사하지 않고 미수령 행을
--      그대로 우편으로 보여 준다(id 'r<주>_<모드>'). 받음 = rewards.claimed_at — 옛 앱의 자동 받기와 같은 칸이라
--      어느 쪽으로 받든 한 번만 받는다.
-- 표는 RLS 로 막고(정책 없음) 읽기·받기는 아래 security definer 함수로만 한다. 운영 발송 함수는
-- authenticated 에게 열지 않는다 — SQL Editor(postgres)에서만 부른다.

-- 1) 표 -----------------------------------------------------------------------------
create table if not exists public.mail (
	id         bigserial primary key,
	user_id    uuid references auth.users(id) on delete cascade,  -- null = 전체 우편
	title      text not null,
	body       text not null default '',
	sender     text not null default '운영팀',
	attach     jsonb not null default '{}'::jsonb,
	new_users  boolean not null default false,  -- 전체 우편: 보낸 뒤 가입한 계정도 받나
	created_at timestamptz not null default now(),
	expires_at timestamptz not null default now() + interval '30 days'
);
create index if not exists mail_user_idx on public.mail (user_id, expires_at);

create table if not exists public.mail_box (
	mail_id    bigint not null references public.mail(id) on delete cascade,
	user_id    uuid not null references auth.users(id) on delete cascade,
	claimed_at timestamptz not null default now(),
	primary key (mail_id, user_id)
);

alter table public.mail enable row level security;
alter table public.mail_box enable row level security;

-- 2) 첨부 검사 — 아는 열쇠만: gold · cans · energy (0 이상 정수), vip_days (1~365), cats · gear ({"id": 장수}) ----------------------
create or replace function public.mail_attach_ok(a jsonb)
returns boolean language plpgsql immutable as $$
declare k text; v jsonb; k2 text; v2 jsonb;
begin
	if a is null or jsonb_typeof(a) <> 'object' then
		return false;
	end if;
	for k, v in select * from jsonb_each(a) loop
		if k in ('gold', 'cans', 'energy') then
			if jsonb_typeof(v) <> 'number' or (v::text)::numeric < 0 or (v::text)::numeric <> floor((v::text)::numeric) then
				return false;
			end if;
		elsif k = 'vip_days' then  -- VIP 이용 일수 1~365 (2026-12-14 쿠폰, ops/coupon.sql)
			if jsonb_typeof(v) <> 'number' or (v::text)::numeric < 1 or (v::text)::numeric > 365
					or (v::text)::numeric <> floor((v::text)::numeric) then
				return false;
			end if;
		elsif k in ('cats', 'gear') then
			if jsonb_typeof(v) <> 'object' then
				return false;
			end if;
			for k2, v2 in select * from jsonb_each(v) loop
				if jsonb_typeof(v2) <> 'number' or (v2::text)::numeric < 1 or length(k2) > 32 then
					return false;
				end if;
			end loop;
		else
			return false;
		end if;
	end loop;
	return true;
end $$;

-- 주 w 가 끝난 시각 (다음 주 월요일 00:00 KST) — week_id() 와 같은 기준.
create or replace function public.week_end_at(w int)
returns timestamptz language sql immutable as $$
	select to_timestamp(313200 + (w::bigint + 1) * 604800);
$$;

-- 랭킹 보상 우편의 첨부. 대전·협동(mode 'battle')은 카드가 그 주 대전 냥이라 bcards {week, n}.
create or replace function public.mail_reward_attach(r public.rewards)
returns jsonb language sql immutable as $$
	select jsonb_strip_nulls(jsonb_build_object(
		'gold', nullif(r.gold, 0),
		'cans', nullif(r.cans, 0),
		'bcards', case when r.cards > 0 then jsonb_build_object('week', r.week_id, 'n', r.cards) end));
$$;

-- 랭킹 보상 우편이 남아 있는 기간 (주가 끝난 뒤).
create or replace function public.mail_reward_days()
returns int language sql immutable as $$ select 30 $$;

-- 3) 내 우편 목록 -----------------------------------------------------------------------
-- [{id, kind: 'admin'|'rank', title, body, sender, attach, sent, left, mode, week, rank}] 최근 것부터, 100통까지.
-- sent = 보낸 시각(유닉스 초), left = 남은 초(서버 시계 — 기기 시간과 무관).
create or replace function public.mail_list()
returns json language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); joined timestamptz; out json;
begin
	if me is null then
		return '[]'::json;
	end if;
	select created_at into joined from auth.users where id = me;
	with m as (
		select 'm' || x.id as id, 'admin' as kind, x.title, x.body, x.sender, x.attach,
			x.created_at as sent_at, x.expires_at as exp_at, null::text as mode, null::int as week, null::int as rnk
		from public.mail x
		where (x.user_id = me or (x.user_id is null and (x.new_users or x.created_at >= joined)))
			and x.expires_at > now()
			and not exists (select 1 from public.mail_box b where b.mail_id = x.id and b.user_id = me)
		union all
		select 'r' || r.week_id || '_' || r.mode, 'rank', '', '', '', public.mail_reward_attach(r),
			public.week_end_at(r.week_id),
			public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()),
			r.mode, r.week_id, r.rank
		from public.rewards r
		where r.user_id = me and r.claimed_at is null
			and public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()) > now()
	)
	select coalesce(json_agg(json_build_object(
			'id', id, 'kind', kind, 'title', title, 'body', body, 'sender', sender, 'attach', attach,
			'sent', extract(epoch from sent_at)::bigint,
			'left', greatest(0, extract(epoch from exp_at - now())::bigint),
			'mode', mode, 'week', week, 'rank', rnk) order by sent_at desc), '[]'::json)
		into out
	from (select * from m order by sent_at desc limit 100) t;
	return out;
end $$;

-- 4) 받기 — 이번에 받은 것만 돌려준다 [{id, kind, attach, mode, week, rank}]. 이미 받았거나 지났거나 남의 것이면 빠진다.
-- 한 통씩 조건부 insert/update 라 두 기기에서 동시에 눌러도 한 번만 받는다.
create or replace function public.mail_claim(p_ids text[])
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); joined timestamptz; i text; mid bigint; w int; md text;
	got jsonb := '[]'::jsonb; a jsonb; rr public.rewards;
begin
	if me is null or p_ids is null then
		return '[]'::json;
	end if;
	select created_at into joined from auth.users where id = me;
	foreach i in array p_ids[1:100] loop
		if i ~ '^m[0-9]+$' then
			mid := substr(i, 2)::bigint;
			select x.attach into a from public.mail x
			where x.id = mid and x.expires_at > now()
				and (x.user_id = me or (x.user_id is null and (x.new_users or x.created_at >= joined)));
			if found then
				insert into public.mail_box (mail_id, user_id) values (mid, me) on conflict do nothing;
				if found then
					got := got || jsonb_build_object('id', i, 'kind', 'admin', 'attach', a);
				end if;
			end if;
		elsif i ~ '^r[0-9]+_[a-z]+$' then
			w := split_part(substr(i, 2), '_', 1)::int;
			md := split_part(substr(i, 2), '_', 2);
			update public.rewards set claimed_at = now()
			where user_id = me and week_id = w and mode = md and claimed_at is null
				and public.week_end_at(w) + make_interval(days => public.mail_reward_days()) > now()
			returning * into rr;
			if found then
				got := got || jsonb_build_object('id', i, 'kind', 'rank', 'attach', public.mail_reward_attach(rr),
					'mode', md, 'week', w, 'rank', rr.rank);
			end if;
		end if;
	end loop;
	return got::json;
end $$;

-- 5) 운영 발송 (SQL Editor 전용) ----------------------------------------------------------
-- 개인 우편: select public.admin_send_mail('<user uuid>', '제목', '본문', '{"cans": 10}', 30);
create or replace function public.admin_send_mail(p_user uuid, p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_sender text default '운영팀')
returns bigint language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
	if p_user is null or not exists (select 1 from auth.users where id = p_user) then
		raise exception 'no such user %', p_user;
	end if;
	if not public.mail_attach_ok(coalesce(p_attach, '{}'::jsonb)) then
		raise exception 'bad attach %', p_attach;
	end if;
	insert into public.mail (user_id, title, body, sender, attach, expires_at)
	values (p_user, left(p_title, 60), left(coalesce(p_body, ''), 1000), left(coalesce(p_sender, '운영팀'), 24),
		coalesce(p_attach, '{}'::jsonb), now() + make_interval(days => greatest(1, least(coalesce(p_days, 30), 365))))
	returning id into nid;
	return nid;
end $$;

-- 닉네임으로 개인 우편 (같은 이름이 둘 이상이면 보내지 않고 오류 — 그때는 uuid 로).
create or replace function public.admin_send_mail_by_name(p_name text, p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_sender text default '운영팀')
returns bigint language plpgsql security definer set search_path = public as $$
declare n int; u uuid;
begin
	select count(*), min(user_id::text)::uuid into n, u from public.profiles where name = p_name;
	if n <> 1 then
		raise exception 'name % matches % users', p_name, n;
	end if;
	return public.admin_send_mail(u, p_title, p_body, p_attach, p_days, p_sender);
end $$;

-- 전체 우편: select public.admin_broadcast_mail('점검 보상', '불편을 드려 죄송합니다', '{"cans": 5, "energy": 10}', 14);
-- p_new_users = true 면 보낸 뒤 가입한 계정도 기간 안에 받는다(가입 선물 등).
create or replace function public.admin_broadcast_mail(p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_new_users boolean default false,
		p_sender text default '운영팀')
returns bigint language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
	if not public.mail_attach_ok(coalesce(p_attach, '{}'::jsonb)) then
		raise exception 'bad attach %', p_attach;
	end if;
	insert into public.mail (user_id, title, body, sender, attach, new_users, expires_at)
	values (null, left(p_title, 60), left(coalesce(p_body, ''), 1000), left(coalesce(p_sender, '운영팀'), 24),
		coalesce(p_attach, '{}'::jsonb), coalesce(p_new_users, false),
		now() + make_interval(days => greatest(1, least(coalesce(p_days, 30), 365))))
	returning id into nid;
	return nid;
end $$;

-- 잘못 보낸 우편 거두기 — 지우지 않고 기간만 끝낸다(이미 받은 사람 몫은 되돌리지 않는다).
create or replace function public.admin_recall_mail(p_id bigint)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	update public.mail set expires_at = now() where id = p_id and expires_at > now();
	get diagnostics n = row_count;
	return n;
end $$;

-- 우편이 몇 명에게 받혔나: select public.admin_mail_stats(12);
create or replace function public.admin_mail_stats(p_id bigint)
returns json language sql stable security definer set search_path = public as $$
	select json_build_object('id', m.id, 'title', m.title, 'to', coalesce(m.user_id::text, 'all'),
		'expires_at', m.expires_at, 'claimed', (select count(*) from public.mail_box b where b.mail_id = m.id))
	from public.mail m where m.id = p_id;
$$;

-- 6) 권한 ------------------------------------------------------------------------------
revoke execute on function public.mail_attach_ok(jsonb) from public, anon;
revoke execute on function public.mail_reward_attach(public.rewards) from public, anon;
revoke execute on function public.admin_send_mail(uuid, text, text, jsonb, int, text) from public, anon, authenticated;
revoke execute on function public.admin_send_mail_by_name(text, text, text, jsonb, int, text) from public, anon, authenticated;
revoke execute on function public.admin_broadcast_mail(text, text, jsonb, int, boolean, text) from public, anon, authenticated;
revoke execute on function public.admin_recall_mail(bigint) from public, anon, authenticated;
revoke execute on function public.admin_mail_stats(bigint) from public, anon, authenticated;
revoke execute on function public.mail_list() from public, anon;
revoke execute on function public.mail_claim(text[]) from public, anon;
grant execute on function public.mail_list() to authenticated;
grant execute on function public.mail_claim(text[]) to authenticated;

-- 확인
select (select string_agg(proname, ',' order by proname) from pg_proc
		where proname in ('mail_list', 'mail_claim', 'admin_send_mail', 'admin_send_mail_by_name',
			'admin_broadcast_mail', 'admin_recall_mail', 'admin_mail_stats', 'mail_attach_ok')) as fns,
	public.mail_attach_ok('{"gold": 100, "cans": 5, "energy": 10, "cats": {"char17": 3}, "gear": {"beam": 1}}') as ok_attach,
	public.mail_attach_ok('{"gems": 1}') as bad_attach,
	(select count(*) from public.rewards where claimed_at is null) as open_rewards;
