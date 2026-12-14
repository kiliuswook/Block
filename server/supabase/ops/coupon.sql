-- 쿠폰 (2026-12-14, docs/systems/coupon.md) — 운영 서버(cattris)에 SQL Editor 로 한 번 실행. 여러 번 돌려도 안전하다.
-- 우편함(ops/mail.sql)이 먼저 깔려 있어야 한다.
--
-- 흐름: 앱 설정 > [쿠폰 입력] → redeem_coupon('코드') → 서버가 코드·기간·수량·중복을 행 잠금으로 확인
--       → 통과하면 그 계정에게 '쿠폰 보상' 개인 우편(mail 표)을 보낸다 → 플레이어가 우편함에서 받는다.
-- 계정(auth.uid()) 기준이라 플랫폼과 상관없다 — 나중에 웹 쿠폰 입력 페이지를 붙여도 같은 함수를 부르면 된다.
-- 표는 RLS 로 막고(정책 없음) 앱은 redeem_coupon 만 부른다. 발급 함수는 authenticated 에게 열지 않는다(SQL Editor 전용).

-- 0) 우편 첨부에 VIP 일수(vip_days)를 더한다 — 1~365 정수. 나머지는 mail.sql 과 같다. -----------------------------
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
		elsif k = 'vip_days' then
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

-- 1) 표 -----------------------------------------------------------------------------
create table if not exists public.coupon (
	code       text primary key check (code ~ '^[A-Z0-9]{4,16}$'),  -- 대문자·숫자 4~16자 (정규화한 꼴)
	rewards    jsonb not null,                                       -- 우편 첨부 형식 그대로 (mail_attach_ok)
	max_uses   int check (max_uses is null or max_uses >= 1),        -- null = 무제한
	used_count int not null default 0,
	starts_at  timestamptz not null default now(),
	expires_at timestamptz not null default now() + interval '30 days',
	active     boolean not null default true,
	memo       text not null default '',
	created_at timestamptz not null default now()
);

create table if not exists public.coupon_use (
	code    text not null references public.coupon(code) on delete cascade,
	user_id uuid not null references auth.users(id) on delete cascade,
	used_at timestamptz not null default now(),
	mail_id bigint,
	unique (code, user_id)  -- 한 계정은 한 쿠폰을 한 번만
);

-- 틀린 시도 기록 (무차별 대입 막기) — 1분 5번 · 하루 30번 (제안값, coupon_try_limits()).
create table if not exists public.coupon_try (
	user_id uuid not null references auth.users(id) on delete cascade,
	at      timestamptz not null default now()
);
create index if not exists coupon_try_user_idx on public.coupon_try (user_id, at);

alter table public.coupon enable row level security;
alter table public.coupon_use enable row level security;
alter table public.coupon_try enable row level security;

-- 2) 도우미 -------------------------------------------------------------------------
-- 입력을 정규화: 공백·하이픈 빼고 대문자.
create or replace function public.coupon_norm(p text)
returns text language sql immutable as $$
	select upper(regexp_replace(coalesce(p, ''), '[\s\-]', '', 'g'));
$$;

-- 틀린 시도 한도 {per_min, per_day} (제안값).
create or replace function public.coupon_try_limits()
returns int[] language sql immutable as $$ select array[5, 30] $$;

-- 3) 쓰기 (앱이 부른다) ----------------------------------------------------------------
-- 돌려주는 값: {"result": ok | not_found | expired | not_started | used_up | already_used | need_login | too_many,
--              "mail_id": 보낸 우편 번호(ok 일 때), "rewards": 첨부(ok 일 때)}
create or replace function public.redeem_coupon(p_code text)
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); c text := public.coupon_norm(p_code); row public.coupon; lim int[] := public.coupon_try_limits();
	res text; nid bigint;
begin
	if me is null then
		return json_build_object('result', 'need_login');
	end if;
	if (select count(*) from public.coupon_try where user_id = me and at > now() - interval '1 minute') >= lim[1]
			or (select count(*) from public.coupon_try where user_id = me and at > now() - interval '1 day') >= lim[2] then
		return json_build_object('result', 'too_many');
	end if;
	if c ~ '^[A-Z0-9]{4,16}$' then
		select * into row from public.coupon where code = c for update;  -- 같은 쿠폰을 동시에 쓰면 차례로
	end if;
	if row.code is null or not row.active then
		res := 'not_found';
	elsif now() < row.starts_at then
		res := 'not_started';
	elsif now() >= row.expires_at then
		res := 'expired';
	elsif exists (select 1 from public.coupon_use where code = c and user_id = me) then
		res := 'already_used';
	elsif row.max_uses is not null and row.used_count >= row.max_uses then
		res := 'used_up';
	end if;
	if res is not null then
		if res = 'not_found' then  -- 없는 코드만 시도로 센다 (이미 쓴 쿠폰을 다시 눌러도 막히지 않게)
			insert into public.coupon_try (user_id) values (me);
			delete from public.coupon_try where at < now() - interval '2 days';  -- 오래된 시도 기록 정리
		end if;
		return json_build_object('result', res);
	end if;
	nid := public.admin_send_mail(me, '쿠폰 보상', '쿠폰 ' || c || ' 보상이에요', row.rewards, 30, '쿠폰');
	insert into public.coupon_use (code, user_id, mail_id) values (c, me, nid);
	update public.coupon set used_count = used_count + 1 where code = c;
	return json_build_object('result', 'ok', 'mail_id', nid, 'rewards', row.rewards);
end $$;

-- 4) 운영 (SQL Editor 전용) ----------------------------------------------------------
-- 한 코드 여럿이 쓰기: select public.admin_create_coupon('WELCOME2027', '{"cans": 30}', null, now(), now() + interval '30 days', '출시 기념');
create or replace function public.admin_create_coupon(p_code text, p_rewards jsonb, p_max_uses int default null,
		p_starts_at timestamptz default now(), p_expires_at timestamptz default now() + interval '30 days',
		p_memo text default '')
returns text language plpgsql security definer set search_path = public as $$
declare c text := public.coupon_norm(p_code);
begin
	if c !~ '^[A-Z0-9]{4,16}$' then
		raise exception 'bad code % (대문자·숫자 4~16자)', p_code;
	end if;
	if not public.mail_attach_ok(coalesce(p_rewards, '{}'::jsonb)) or p_rewards = '{}'::jsonb then
		raise exception 'bad rewards %', p_rewards;
	end if;
	if p_expires_at <= coalesce(p_starts_at, now()) then
		raise exception 'expires_at must be after starts_at';
	end if;
	insert into public.coupon (code, rewards, max_uses, starts_at, expires_at, memo)
	values (c, p_rewards, p_max_uses, coalesce(p_starts_at, now()), p_expires_at, left(coalesce(p_memo, ''), 200));
	return c;
end $$;

-- 1회용 코드 여러 개: select unnest(public.admin_make_coupons(100, '{"gold": 3000}', now() + interval '60 days', '이벤트 당첨', 'EV'));
-- 글자는 헷갈리는 0·O·1·I 를 뺀 32자. p_len = 접두어 포함 길이(기본 10).
create or replace function public.admin_make_coupons(p_count int, p_rewards jsonb,
		p_expires_at timestamptz default now() + interval '30 days', p_memo text default '',
		p_prefix text default '', p_len int default 10)
returns text[] language plpgsql security definer set search_path = public as $$
declare abc text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; out text[] := '{}'; c text; pre text := public.coupon_norm(p_prefix);
	tries int := 0;
begin
	if p_count < 1 or p_count > 10000 then
		raise exception 'count 1..10000';
	end if;
	if p_len < length(pre) + 6 or p_len > 16 then
		raise exception 'len must be prefix + 6 .. 16';
	end if;
	while coalesce(array_length(out, 1), 0) < p_count loop
		tries := tries + 1;
		if tries > p_count * 20 then
			raise exception 'too many collisions';
		end if;
		c := pre;
		for i in 1 .. p_len - length(pre) loop
			c := c || substr(abc, 1 + floor(random() * 32)::int, 1);
		end loop;
		begin
			perform public.admin_create_coupon(c, p_rewards, 1, now(), p_expires_at, p_memo);
			out := out || c;
		exception when unique_violation then
			null;  -- 겹치면 다시
		end;
	end loop;
	return out;
end $$;

-- 쿠폰 끄기 (지우지 않는다 — 이미 받은 몫은 그대로, 이후 입력은 not_found).
create or replace function public.admin_disable_coupon(p_code text)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	update public.coupon set active = false where code = public.coupon_norm(p_code) and active;
	get diagnostics n = row_count;
	return n;
end $$;

-- 쿠폰 현황.
create or replace function public.admin_coupon_stats(p_code text)
returns json language sql stable security definer set search_path = public as $$
	select json_build_object('code', c.code, 'active', c.active, 'used', c.used_count, 'max', c.max_uses,
		'starts_at', c.starts_at, 'expires_at', c.expires_at, 'rewards', c.rewards, 'memo', c.memo)
	from public.coupon c where c.code = public.coupon_norm(p_code);
$$;

-- 5) 권한 ------------------------------------------------------------------------------
revoke execute on function public.mail_attach_ok(jsonb) from public, anon;
revoke execute on function public.coupon_norm(text) from public, anon;
revoke execute on function public.coupon_try_limits() from public, anon;
revoke execute on function public.admin_create_coupon(text, jsonb, int, timestamptz, timestamptz, text) from public, anon, authenticated;
revoke execute on function public.admin_make_coupons(int, jsonb, timestamptz, text, text, int) from public, anon, authenticated;
revoke execute on function public.admin_disable_coupon(text) from public, anon, authenticated;
revoke execute on function public.admin_coupon_stats(text) from public, anon, authenticated;
revoke execute on function public.redeem_coupon(text) from public, anon;
grant execute on function public.redeem_coupon(text) to authenticated;

-- 확인
select (select string_agg(proname, ',' order by proname) from pg_proc
		where proname in ('redeem_coupon', 'admin_create_coupon', 'admin_make_coupons', 'admin_disable_coupon',
			'admin_coupon_stats', 'coupon_norm', 'mail_attach_ok')) as fns,
	public.mail_attach_ok('{"vip_days": 30, "gold": 100}') as vip_ok,
	public.mail_attach_ok('{"vip_days": 0}') as vip_bad,
	public.coupon_norm(' ab-cd 12 ') as norm;
