-- 운영툴(백오피스 웹) 서버 함수 (2026-12-14, docs/systems/admin_tool.md) — 운영 서버(cattris) SQL Editor 로 실행.
-- 여러 번 돌려도 안전하다. mail.sql · coupon.sql 뒤에 돌린다(쿠폰 표가 아직 없으면 쿠폰 함수는 부를 때만 실패한다).
--
-- 잠금은 서버가 한다: 웹 페이지는 anon 키(공개 값)만 갖고, 모든 adm_* 함수가 맨 앞에서 adm_guard() 로
-- "구글로 로그인했고 그 구글 이메일이 admin_emails 에 있는 계정"인지 확인한다. 아니면 'not admin' 오류.
-- 이메일·비밀번호 가입으로 같은 주소를 흉내 내지 못하게, auth.identities 의 google 신원 이메일을 본다.
-- service_role 키는 어디에도 쓰지 않는다.

-- 1) 운영자 · 운영 기록 · 활동일 ----------------------------------------------------------------
create table if not exists public.admin_emails (
	email    text primary key,
	memo     text not null default '',
	added_at timestamptz not null default now()
);
insert into public.admin_emails (email, memo) values ('contact@wonderwheel.co.kr', '원더') on conflict do nothing;

create table if not exists public.admin_log (
	id          bigserial primary key,
	admin_id    uuid,
	admin_email text not null default '',
	action      text not null,
	target      text not null default '',
	detail      jsonb not null default '{}'::jsonb,
	at          timestamptz not null default now()
);
create index if not exists admin_log_at_idx on public.admin_log (at desc);
create index if not exists admin_log_target_idx on public.admin_log (target, at desc);

-- 하루 한 줄 활동 기록(KST 날짜). 앱을 바꾸지 않고 서버 트리거로 센다:
-- 세이브 올림 · 점수 올림 · 멀티 판 기록 때. 이 SQL 을 돌린 날부터 쌓인다(그 전 DAU 는 없다).
create table if not exists public.activity_day (
	user_id uuid not null references auth.users(id) on delete cascade,
	day     date not null,
	primary key (user_id, day)
);
create index if not exists activity_day_day_idx on public.activity_day (day);

alter table public.admin_emails enable row level security;   -- 정책 없음: 함수로만
alter table public.admin_log enable row level security;
alter table public.activity_day enable row level security;

create or replace function public.activity_touch() returns trigger
language plpgsql security definer set search_path = public as $$
begin
	begin
		insert into public.activity_day (user_id, day)
		values (new.user_id, (now() at time zone 'Asia/Seoul')::date) on conflict do nothing;
	exception when others then
		null;  -- 기록 실패가 게임 쓰기를 막으면 안 된다
	end;
	return null;
end $$;
revoke execute on function public.activity_touch() from public, anon, authenticated;

drop trigger if exists activity_saves on public.saves;
create trigger activity_saves after insert or update on public.saves
	for each row execute function public.activity_touch();
drop trigger if exists activity_scores on public.scores;
create trigger activity_scores after insert or update on public.scores
	for each row execute function public.activity_touch();
drop trigger if exists activity_coop on public.coop_trophy_log;
create trigger activity_coop after insert on public.coop_trophy_log
	for each row execute function public.activity_touch();
drop trigger if exists activity_battle on public.battle_results;
create trigger activity_battle after insert on public.battle_results
	for each row execute function public.activity_touch();

-- 2) 운영자 확인 --------------------------------------------------------------------------------
create or replace function public.adm_is_admin()
returns boolean language sql stable security definer set search_path = public, auth as $$
	select auth.uid() is not null and exists (
		select 1
		from auth.users u
		join auth.identities i on i.user_id = u.id and i.provider = 'google'
		join public.admin_emails a on lower(a.email) = lower(i.identity_data ->> 'email')
		where u.id = auth.uid()
			and not coalesce(u.is_anonymous, false)
			and lower(coalesce(auth.jwt() ->> 'email', '')) = lower(a.email)
	);
$$;

create or replace function public.adm_guard()
returns void language plpgsql stable security definer set search_path = public as $$
begin
	if not public.adm_is_admin() then
		raise exception 'not admin' using errcode = '42501';
	end if;
end $$;

create or replace function public.adm_log(p_action text, p_target text, p_detail jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
	insert into public.admin_log (admin_id, admin_email, action, target, detail)
	values (auth.uid(), coalesce(auth.jwt() ->> 'email', ''), p_action, coalesce(p_target, ''), coalesce(p_detail, '{}'::jsonb));
end $$;

-- 로그인 확인용(운영자가 아니어도 부를 수 있다 — 화면이 "권한 없음"을 보여 주려고).
create or replace function public.adm_whoami()
returns json language sql stable security definer set search_path = public as $$
	select json_build_object('uid', auth.uid(), 'email', auth.jwt() ->> 'email', 'admin', public.adm_is_admin());
$$;

-- 3) 유저 --------------------------------------------------------------------------------------
-- p_sort: new(가입 최근) · active(세이브 최근) · trophy · level
create or replace function public.adm_users(p_q text default '', p_sort text default 'new',
		p_limit int default 50, p_offset int default 0)
returns json language plpgsql stable security definer set search_path = public, auth as $$
declare q text := trim(coalesce(p_q, '')); res json; total int;
begin
	perform public.adm_guard();
	with base as (
		select u.id, u.email, coalesce(u.is_anonymous, false) as anon, u.created_at, u.last_sign_in_at,
			coalesce(u.raw_app_meta_data -> 'providers', '[]'::jsonb) as providers,
			coalesce(nullif(p.name, ''), s.data ->> 'nickname', bt.name, '') as name,
			coalesce(p.level, (s.data ->> 'account_level')::int, 0) as level,
			bt.trophy, s.updated_at as save_at,
			case when (s.data ->> 'vip_until') >= to_char(now() at time zone 'Asia/Seoul', 'YYYY-MM-DD') then true else false end as vip,
			exists (select 1 from public.admin_excluded x where x.user_id = u.id) as excluded,
			coalesce((s.data ->> 'games_played')::int, 0) > 0 or bt.user_id is not null as played
		from auth.users u
		left join public.profiles p on p.user_id = u.id
		left join public.saves s on s.user_id = u.id
		left join public.battle_trophies bt on bt.user_id = u.id
	), hit as (
		select * from base b
		where q = ''
			or b.id::text like lower(q) || '%'
			or b.email ilike '%' || q || '%'
			or b.name ilike '%' || q || '%'
	)
	select count(*) into total from hit;
	with base as (
		select u.id, u.email, coalesce(u.is_anonymous, false) as anon, u.created_at, u.last_sign_in_at,
			coalesce(u.raw_app_meta_data -> 'providers', '[]'::jsonb) as providers,
			coalesce(nullif(p.name, ''), s.data ->> 'nickname', bt.name, '') as name,
			coalesce(p.level, (s.data ->> 'account_level')::int, 0) as level,
			bt.trophy, s.updated_at as save_at,
			case when (s.data ->> 'vip_until') >= to_char(now() at time zone 'Asia/Seoul', 'YYYY-MM-DD') then true else false end as vip,
			exists (select 1 from public.admin_excluded x where x.user_id = u.id) as excluded,
			coalesce((s.data ->> 'games_played')::int, 0) > 0 or bt.user_id is not null as played
		from auth.users u
		left join public.profiles p on p.user_id = u.id
		left join public.saves s on s.user_id = u.id
		left join public.battle_trophies bt on bt.user_id = u.id
	), hit as (
		select * from base b
		where q = ''
			or b.id::text like lower(q) || '%'
			or b.email ilike '%' || q || '%'
			or b.name ilike '%' || q || '%'
	), ordered as (
		select h.*, row_number() over (order by
			case when p_sort = 'trophy' then coalesce(h.trophy, -1) when p_sort = 'level' then h.level else 0 end desc,
			case when p_sort = 'active' then coalesce(h.save_at, h.created_at) else h.created_at end desc) as ord
		from hit h
	)
	select coalesce(json_agg(o order by o.ord), '[]'::json) into res
	from (select * from ordered order by ord offset greatest(p_offset, 0) limit least(greatest(p_limit, 1), 200)) o;
	return json_build_object('total', total, 'rows', res);
end $$;

create or replace function public.adm_user(p_user uuid)
returns json language plpgsql stable security definer set search_path = public, auth as $$
declare out jsonb; coupons jsonb := '[]'::jsonb;
begin
	perform public.adm_guard();
	if to_regclass('public.coupon_use') is not null then
		execute 'select coalesce(jsonb_agg(jsonb_build_object(''code'', code, ''used_at'', used_at, ''mail_id'', mail_id)
			order by used_at desc), ''[]''::jsonb) from public.coupon_use where user_id = $1' into coupons using p_user;
	end if;
	select jsonb_build_object(
		'auth', (select jsonb_build_object('id', u.id, 'email', u.email, 'anon', coalesce(u.is_anonymous, false),
				'created_at', u.created_at, 'last_sign_in_at', u.last_sign_in_at,
				'providers', coalesce(u.raw_app_meta_data -> 'providers', '[]'::jsonb))
			from auth.users u where u.id = p_user),
		'profile', (select to_jsonb(p) from public.profiles p where p.user_id = p_user),
		'save', (select jsonb_build_object('rev', s.rev, 'updated_at', s.updated_at, 'data', s.data)
			from public.saves s where s.user_id = p_user),
		'trophy', (select to_jsonb(t) from public.battle_trophies t where t.user_id = p_user),
		'scores', (select coalesce(jsonb_agg(jsonb_build_object('mode', mode, 'week_id', week_id, 'value', value,
				'updated_at', updated_at) order by updated_at desc), '[]'::jsonb)
			from (select * from public.scores where user_id = p_user order by updated_at desc limit 30) x),
		'week_ranks', (select coalesce(jsonb_agg(to_jsonb(w) order by w.week_id desc), '[]'::jsonb)
			from (select * from public.week_ranks where user_id = p_user order by week_id desc limit 20) w),
		'games', (select coalesce(jsonb_agg(g order by g.at desc), '[]'::jsonb) from (
				(select 'coop' as kind, place as rank, floors, delta, trophy, created_at as at
					from public.coop_trophy_log where user_id = p_user order by created_at desc limit 30)
				union all
				(select 'battle', s.rank, r.floors, s.delta, s.trophy, s.created_at
					from public.battle_settled s left join public.battle_results r on r.match_id = s.match_id and r.user_id = s.user_id
					where s.user_id = p_user order by s.created_at desc limit 30)
			) g),
		'active_days', (select coalesce(jsonb_agg(day order by day desc), '[]'::jsonb)
			from (select day from public.activity_day where user_id = p_user order by day desc limit 60) d),
		'mails', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'title', m.title, 'sender', m.sender,
				'attach', m.attach, 'created_at', m.created_at, 'expires_at', m.expires_at,
				'claimed_at', (select b.claimed_at from public.mail_box b where b.mail_id = m.id and b.user_id = p_user))
				order by m.id desc), '[]'::jsonb)
			from (select * from public.mail where user_id = p_user order by id desc limit 30) m),
		'broadcast_claimed', (select count(*) from public.mail_box b join public.mail m on m.id = b.mail_id
			where b.user_id = p_user and m.user_id is null),
		'rewards', (select coalesce(jsonb_agg(to_jsonb(r) order by r.week_id desc), '[]'::jsonb)
			from (select * from public.rewards where user_id = p_user order by week_id desc limit 20) r),
		'coupons', coupons,
		'excluded', (select reason from public.admin_excluded x where x.user_id = p_user),
		'log', (select coalesce(jsonb_agg(to_jsonb(l) order by l.at desc), '[]'::jsonb)
			from (select * from public.admin_log where target = p_user::text order by at desc limit 30) l)
	) into out;
	return out;
end $$;

-- 트로피 고치기(대전·협동 공용 점수). 잘못 오른·내린 점수 바로잡기용.
create or replace function public.adm_set_trophy(p_user uuid, p_trophy int, p_reason text default '')
returns json language plpgsql security definer set search_path = public as $$
declare old int;
begin
	perform public.adm_guard();
	if p_trophy < 0 or p_trophy > 100000 then
		raise exception 'trophy 0..100000';
	end if;
	select trophy into old from public.battle_trophies where user_id = p_user for update;
	if old is null then
		raise exception 'no trophy row (멀티를 한 번도 안 한 유저)';
	end if;
	update public.battle_trophies set trophy = p_trophy, best = greatest(best, p_trophy), updated_at = now()
	where user_id = p_user;
	perform public.adm_log('set_trophy', p_user::text, jsonb_build_object('from', old, 'to', p_trophy, 'reason', p_reason));
	return json_build_object('from', old, 'to', p_trophy);
end $$;

-- 랭킹 기록 한 줄 지우기(부정 기록 등). 지운 값은 운영 기록에 남긴다.
create or replace function public.adm_delete_score(p_user uuid, p_mode text, p_week int, p_reason text default '')
returns int language plpgsql security definer set search_path = public as $$
declare v int;
begin
	perform public.adm_guard();
	delete from public.scores where user_id = p_user and mode = p_mode and week_id = p_week returning value into v;
	if v is null then
		return 0;
	end if;
	perform public.adm_log('delete_score', p_user::text,
		jsonb_build_object('mode', p_mode, 'week_id', p_week, 'value', v, 'reason', p_reason));
	return 1;
end $$;

-- 4) 우편(보상 지급) ---------------------------------------------------------------------------
create or replace function public.adm_send_mail(p_user uuid, p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30)
returns bigint language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
	perform public.adm_guard();
	nid := public.admin_send_mail(p_user, p_title, p_body, p_attach, p_days, '운영팀');
	perform public.adm_log('send_mail', p_user::text, jsonb_build_object('mail_id', nid, 'title', p_title, 'attach', p_attach));
	return nid;
end $$;

create or replace function public.adm_broadcast_mail(p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_new_users boolean default false)
returns bigint language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
	perform public.adm_guard();
	nid := public.admin_broadcast_mail(p_title, p_body, p_attach, p_days, p_new_users, '운영팀');
	perform public.adm_log('broadcast_mail', 'all', jsonb_build_object('mail_id', nid, 'title', p_title,
		'attach', p_attach, 'new_users', p_new_users));
	return nid;
end $$;

create or replace function public.adm_mails(p_kind text default 'all', p_limit int default 50)
returns json language plpgsql stable security definer set search_path = public as $$
declare res json;
begin
	perform public.adm_guard();
	select coalesce(json_agg(x order by x.id desc), '[]'::json) into res from (
		select m.id, m.user_id, m.title, m.body, m.sender, m.attach, m.new_users, m.created_at, m.expires_at,
			(m.expires_at > now()) as live,
			(select coalesce(nullif(p.name, ''), '') from public.profiles p where p.user_id = m.user_id) as to_name,
			(select count(*) from public.mail_box b where b.mail_id = m.id) as claimed
		from public.mail m
		where p_kind = 'all' or (p_kind = 'broadcast' and m.user_id is null) or (p_kind = 'personal' and m.user_id is not null)
		order by m.id desc limit least(greatest(p_limit, 1), 300)
	) x;
	return res;
end $$;

create or replace function public.adm_recall_mail(p_id bigint)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	perform public.adm_guard();
	n := public.admin_recall_mail(p_id);
	perform public.adm_log('recall_mail', p_id::text, jsonb_build_object('changed', n));
	return n;
end $$;

-- 5) 쿠폰 (coupon.sql 의 표·함수를 감싼다) -----------------------------------------------------------
create or replace function public.adm_coupons(p_q text default '', p_limit int default 100)
returns json language plpgsql stable security definer set search_path = public as $$
declare res json; q text := trim(coalesce(p_q, ''));
begin
	perform public.adm_guard();
	if to_regclass('public.coupon') is null then
		raise exception 'coupon 표가 없습니다 — ops/coupon.sql 을 먼저 실행하세요';
	end if;
	execute 'select coalesce(json_agg(c order by c.created_at desc, c.code), ''[]''::json) from (
		select code, rewards, max_uses, used_count, starts_at, expires_at, active, memo, created_at,
			case when not active then ''off'' when now() < starts_at then ''soon'' when now() >= expires_at then ''expired''
				when max_uses is not null and used_count >= max_uses then ''used_up'' else ''live'' end as state
		from public.coupon
		where $1 = '''' or code ilike ''%'' || $1 || ''%'' or memo ilike ''%'' || $1 || ''%''
		order by created_at desc, code limit $2) c' into res using q, least(greatest(p_limit, 1), 2000);
	return res;
end $$;

create or replace function public.adm_coupon_create(p_code text, p_rewards jsonb, p_max_uses int default null,
		p_starts_at timestamptz default now(), p_expires_at timestamptz default now() + interval '30 days',
		p_memo text default '')
returns text language plpgsql security definer set search_path = public as $$
declare c text;
begin
	perform public.adm_guard();
	c := public.admin_create_coupon(p_code, p_rewards, p_max_uses, p_starts_at, p_expires_at, p_memo);
	perform public.adm_log('coupon_create', c, jsonb_build_object('rewards', p_rewards, 'max_uses', p_max_uses,
		'starts_at', p_starts_at, 'expires_at', p_expires_at, 'memo', p_memo));
	return c;
end $$;

create or replace function public.adm_coupon_make(p_count int, p_rewards jsonb,
		p_expires_at timestamptz default now() + interval '30 days', p_memo text default '',
		p_prefix text default '', p_len int default 10)
returns text[] language plpgsql security definer set search_path = public as $$
declare out text[];
begin
	perform public.adm_guard();
	if p_count > 2000 then
		raise exception '한 번에 2000개까지';
	end if;
	out := public.admin_make_coupons(p_count, p_rewards, p_expires_at, p_memo, p_prefix, p_len);
	perform public.adm_log('coupon_make', coalesce(nullif(p_prefix, ''), '*'), jsonb_build_object('count', p_count,
		'rewards', p_rewards, 'expires_at', p_expires_at, 'memo', p_memo));
	return out;
end $$;

create or replace function public.adm_coupon_set_active(p_code text, p_active boolean)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	perform public.adm_guard();
	execute 'update public.coupon set active = $2 where code = public.coupon_norm($1) and active <> $2'
		using p_code, p_active;
	get diagnostics n = row_count;
	perform public.adm_log(case when p_active then 'coupon_on' else 'coupon_off' end, public.coupon_norm(p_code), '{}'::jsonb);
	return n;
end $$;

create or replace function public.adm_coupon_uses(p_code text, p_limit int default 200)
returns json language plpgsql stable security definer set search_path = public as $$
declare res json;
begin
	perform public.adm_guard();
	execute 'select coalesce(json_agg(x order by x.used_at desc), ''[]''::json) from (
		select cu.user_id, cu.used_at, cu.mail_id,
			(select coalesce(nullif(p.name, ''''), '''') from public.profiles p where p.user_id = cu.user_id) as name,
			exists (select 1 from public.mail_box b where b.mail_id = cu.mail_id and b.user_id = cu.user_id) as claimed
		from public.coupon_use cu where cu.code = public.coupon_norm($1) order by cu.used_at desc limit $2) x'
		into res using p_code, least(greatest(p_limit, 1), 2000);
	return res;
end $$;

-- 6) 지표 --------------------------------------------------------------------------------------
-- 날짜는 모두 KST. 집계에서 뺀 계정(admin_excluded — 12/4~6 시험 계정 등)은 모든 지표에서 빠진다.
-- "플레이한 계정" = 1판 이상 한 계정: 세이브 games_played > 0 이거나 서버에 판 기록(멀티 트로피·순위·play_log)이 있다.
-- DAU 는 activity_day(이 SQL 을 돌린 날부터), "최근 세이브" 는 saves.updated_at 기준 근사치.
create table if not exists public.admin_excluded (
	user_id  uuid primary key references auth.users(id) on delete cascade,
	reason   text not null default '',
	added_at timestamptz not null default now()
);
alter table public.admin_excluded enable row level security;
-- 2026-12-14 원더 "12/4~6 시험 계정은 지우거나 집계에서 빼기" → 지우지 않고 집계에서 뺀다(되돌릴 수 있게).
insert into public.admin_excluded (user_id, reason)
select id, '12/4~6 시험 계정' from auth.users
where (created_at at time zone 'Asia/Seoul')::date between date '2026-12-04' and date '2026-12-06'
on conflict do nothing;

-- 계정마다 한 줄: 만든 날(KST) · 익명 · 플레이 여부 · 집계 제외 여부.
create or replace function public.admaccounts()
returns table (user_id uuid, made date, anon boolean, played boolean, excluded boolean)
language sql stable security definer set search_path = public, auth as $$
	select u.id, (u.created_at at time zone 'Asia/Seoul')::date, coalesce(u.is_anonymous, false),
		coalesce((s.data ->> 'games_played')::int, 0) > 0
			or exists (select 1 from public.coop_trophy_log l where l.user_id = u.id)
			or exists (select 1 from public.battle_settled b where b.user_id = u.id)
			or exists (select 1 from public.scores c where c.user_id = u.id)
			or exists (select 1 from public.play_log p where p.user_id = u.id),
		exists (select 1 from public.admin_excluded x where x.user_id = u.id)
	from auth.users u left join public.saves s on s.user_id = u.id;
$$;

create or replace function public.adm_set_excluded(p_user uuid, p_on boolean, p_reason text default '')
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	perform public.adm_guard();
	if p_on then
		insert into public.admin_excluded (user_id, reason) values (p_user, coalesce(p_reason, '')) on conflict do nothing;
	else
		delete from public.admin_excluded where user_id = p_user;
	end if;
	get diagnostics n = row_count;
	perform public.adm_log(case when p_on then 'exclude' else 'include' end, p_user::text, jsonb_build_object('reason', p_reason));
	return n;
end $$;

create or replace function public.adm_metrics(p_days int default 30)
returns json language plpgsql stable security definer set search_path = public, auth as $$
declare n int := least(greatest(coalesce(p_days, 30), 7), 180);
	today date := (now() at time zone 'Asia/Seoul')::date; res json; coupon_daily jsonb := '{}'::jsonb;
	coupon_total int := 0; since timestamptz := ((today - n + 1)::timestamp at time zone 'Asia/Seoul');
begin
	perform public.adm_guard();
	if to_regclass('public.coupon_use') is not null then
		execute 'select coalesce(jsonb_object_agg(d, c), ''{}''::jsonb) from (
			select (used_at at time zone ''Asia/Seoul'')::date::text d, count(*) c from public.coupon_use cu
			where used_at >= $1 and not exists (select 1 from public.admin_excluded x where x.user_id = cu.user_id) group by 1) x'
			into coupon_daily using since;
		execute 'select count(*) from public.coupon_use cu where not exists (select 1 from public.admin_excluded x where x.user_id = cu.user_id)'
			into coupon_total;
	end if;
	-- 2026-12-21 원더 "지표가 실제 플레이 유저가 맞는지": DAU·WAU·MAU·리텐션은 그날 판을 친 계정(pd)으로 센다.
	-- 앱만 열고 판을 안 친 계정(웹 체험판 방문·시험 접속 포함)은 opened_* 로 따로 보여 준다(activity_day).
	with acc as (
		select * from public.admaccounts()
	), pd as (
		select distinct z.user_id, z.day from (
			select user_id, (at at time zone 'Asia/Seoul')::date as day from public.play_log where at >= now() - interval '200 days'
			union all
			select user_id, (created_at at time zone 'Asia/Seoul')::date from public.coop_trophy_log where created_at >= now() - interval '200 days'
			union all
			select user_id, (created_at at time zone 'Asia/Seoul')::date from public.battle_settled where created_at >= now() - interval '200 days'
		) z where not exists (select 1 from public.admin_excluded x where x.user_id = z.user_id)
	), days as (
		select generate_series(today - n + 1, today, interval '1 day')::date as d
	), su as (
		select made d, count(*) c, count(*) filter (where played) played, count(*) filter (where not anon) linked
		from acc where not excluded and made > today - n group by 1
	), act as (
		select day d, count(*) c from pd where day > today - n group by 1
	), opn as (
		select day d, count(*) c from public.activity_day a
		where day > today - n and not exists (select 1 from public.admin_excluded x where x.user_id = a.user_id) group by 1
	), mg as (
		select d, sum(c) c, count(distinct u) players from (
			select (created_at at time zone 'Asia/Seoul')::date d, 1 c, user_id u from public.coop_trophy_log where created_at >= since
			union all
			select (created_at at time zone 'Asia/Seoul')::date, 1, user_id from public.battle_settled where created_at >= since
		) z where not exists (select 1 from public.admin_excluded x where x.user_id = z.u) group by d
	), mc as (
		select (claimed_at at time zone 'Asia/Seoul')::date d, count(*) c from public.mail_box b
		where claimed_at >= since and not exists (select 1 from public.admin_excluded x where x.user_id = b.user_id) group by 1
	), sv as (
		select (updated_at at time zone 'Asia/Seoul')::date d, count(*) c from public.saves s
		where updated_at >= since and not exists (select 1 from public.admin_excluded x where x.user_id = s.user_id) group by 1
	)
	select json_build_object(
		'today', today,
		'totals', (select json_build_object(
			'played', count(*) filter (where played and not excluded),
			'created', count(*) filter (where not excluded),
			'excluded', count(*) filter (where excluded),
			'linked', count(*) filter (where played and not excluded and not anon),
			'played_today', count(*) filter (where played and not excluded and made = today),
			'played_7d', count(*) filter (where played and not excluded and made > today - 7),
			'new_today', count(*) filter (where not excluded and made = today),
			'new_7d', count(*) filter (where not excluded and made > today - 7))
			from acc),
		'active', json_build_object(
			'dau', (select count(*) from pd where day = today),
			'wau', (select count(distinct user_id) from pd where day > today - 7),
			'mau', (select count(distinct user_id) from pd where day > today - 30),
			'since', (select min(day) from pd),
			'opened_dau', (select count(*) from public.activity_day a where day = today
				and not exists (select 1 from public.admin_excluded x where x.user_id = a.user_id)),
			'opened_wau', (select count(distinct user_id) from public.activity_day a where day > today - 7
				and not exists (select 1 from public.admin_excluded x where x.user_id = a.user_id)),
			'save_1d', (select count(*) from public.saves s where updated_at > now() - interval '1 day'
				and not exists (select 1 from public.admin_excluded x where x.user_id = s.user_id)),
			'save_7d', (select count(*) from public.saves s where updated_at > now() - interval '7 days'
				and not exists (select 1 from public.admin_excluded x where x.user_id = s.user_id)),
			'save_30d', (select count(*) from public.saves s where updated_at > now() - interval '30 days'
				and not exists (select 1 from public.admin_excluded x where x.user_id = s.user_id))),
		'multi', json_build_object(
			'players', (select count(*) from public.battle_trophies t
				where not exists (select 1 from public.admin_excluded x where x.user_id = t.user_id)),
			'games_7d', (select count(*) from public.coop_trophy_log l where created_at > now() - interval '7 days'
					and not exists (select 1 from public.admin_excluded x where x.user_id = l.user_id))
				+ (select count(*) from public.battle_settled b where created_at > now() - interval '7 days'
					and not exists (select 1 from public.admin_excluded x where x.user_id = b.user_id))),
		'vip_now', (select count(*) from public.saves s
			where (data ->> 'vip_until') >= to_char(now() at time zone 'Asia/Seoul', 'YYYY-MM-DD')
				and not exists (select 1 from public.admin_excluded x where x.user_id = s.user_id)),
		'coupon_total', coupon_total,
		'daily', (select json_agg(json_build_object(
				'd', days.d,
				'signups', coalesce(su.c, 0), 'played', coalesce(su.played, 0), 'linked', coalesce(su.linked, 0),
				'dau', coalesce(act.c, 0), 'opened', coalesce(opn.c, 0),
				'saves', coalesce(sv.c, 0),
				'multi_games', coalesce(mg.c, 0), 'multi_players', coalesce(mg.players, 0),
				'mail_claims', coalesce(mc.c, 0),
				'coupon_uses', coalesce((coupon_daily ->> days.d::text)::int, 0)) order by days.d)
			from days left join su on su.d = days.d left join act on act.d = days.d left join opn on opn.d = days.d left join mg on mg.d = days.d
				left join mc on mc.d = days.d left join sv on sv.d = days.d),
		'tiers', (select json_build_object(
				'평민', count(*) filter (where trophy < 1200),
				'중수', count(*) filter (where trophy >= 1200 and trophy < 1500),
				'고수', count(*) filter (where trophy >= 1500 and trophy < 1800),
				'초인', count(*) filter (where trophy >= 1800 and trophy < 2200),
				'신', count(*) filter (where trophy >= 2200))
			from public.battle_trophies t where not exists (select 1 from public.admin_excluded x where x.user_id = t.user_id)),
		'levels', (select coalesce(json_agg(json_build_object('lv', b, 'n', c) order by b), '[]'::json) from (
				select least(level / 5 * 5, 50) b, count(*) c from public.profiles p
				where not exists (select 1 from public.admin_excluded x where x.user_id = p.user_id) group by 1) l),
		'retention', (select coalesce(json_agg(json_build_object('d', r.d, 'n', r.n, 'd1', r.d1, 'd7', r.d7) order by r.d), '[]'::json) from (
				select a.made d, count(*) n,
					count(*) filter (where exists (select 1 from pd where pd.user_id = a.user_id and pd.day = a.made + 1)) d1,
					count(*) filter (where exists (select 1 from pd where pd.user_id = a.user_id and pd.day = a.made + 7)) d7
				from acc a
				where not a.excluded and a.played
					and a.made >= coalesce((select min((at at time zone 'Asia/Seoul')::date) from public.play_log), today) and a.made > today - n
				group by 1) r)
	) into res;
	return res;
end $$;

create or replace function public.adm_logs(p_limit int default 100)
returns json language plpgsql stable security definer set search_path = public as $$
declare res json;
begin
	perform public.adm_guard();
	select coalesce(json_agg(l order by l.at desc), '[]'::json) into res
	from (select * from public.admin_log order by at desc limit least(greatest(p_limit, 1), 500)) l;
	return res;
end $$;

-- 7) 권한 --------------------------------------------------------------------------------------
do $$
declare f text;
begin
	foreach f in array array[
		'adm_is_admin()', 'adm_guard()', 'adm_log(text, text, jsonb)', 'adm_whoami()',
		'adm_users(text, text, int, int)', 'adm_user(uuid)', 'adm_set_trophy(uuid, int, text)',
		'adm_delete_score(uuid, text, int, text)',
		'adm_send_mail(uuid, text, text, jsonb, int)', 'adm_broadcast_mail(text, text, jsonb, int, boolean)',
		'adm_mails(text, int)', 'adm_recall_mail(bigint)',
		'adm_coupons(text, int)', 'adm_coupon_create(text, jsonb, int, timestamptz, timestamptz, text)',
		'adm_coupon_make(int, jsonb, timestamptz, text, text, int)', 'adm_coupon_set_active(text, boolean)',
		'adm_coupon_uses(text, int)', 'adm_metrics(int)', 'adm_logs(int)', 'adm_set_excluded(uuid, boolean, text)', 'admaccounts()']
	loop
		execute format('revoke execute on function public.%s from public, anon', f);
	end loop;
	-- 웹이 부르는 것만 authenticated 에 연다(안에서 adm_guard 로 다시 막는다).
	foreach f in array array[
		'adm_whoami()', 'adm_users(text, text, int, int)', 'adm_user(uuid)', 'adm_set_trophy(uuid, int, text)',
		'adm_delete_score(uuid, text, int, text)',
		'adm_send_mail(uuid, text, text, jsonb, int)', 'adm_broadcast_mail(text, text, jsonb, int, boolean)',
		'adm_mails(text, int)', 'adm_recall_mail(bigint)',
		'adm_coupons(text, int)', 'adm_coupon_create(text, jsonb, int, timestamptz, timestamptz, text)',
		'adm_coupon_make(int, jsonb, timestamptz, text, text, int)', 'adm_coupon_set_active(text, boolean)',
		'adm_coupon_uses(text, int)', 'adm_metrics(int)', 'adm_logs(int)', 'adm_set_excluded(uuid, boolean, text)']
	loop
		execute format('grant execute on function public.%s to authenticated', f);
	end loop;
	foreach f in array array['adm_is_admin()', 'adm_guard()', 'adm_log(text, text, jsonb)', 'admaccounts()'] loop
		execute format('revoke execute on function public.%s from authenticated', f);
	end loop;
end $$;

-- 확인: 운영자 이메일 · 함수 수 · 활동 트리거 수
select (select string_agg(email, ',') from public.admin_emails) as admins,
	(select count(*) from pg_proc where proname like 'adm\_%') as adm_fns,
	(select count(*) from pg_trigger where tgname like 'activity\_%') as activity_triggers,
	to_regclass('public.coupon') is not null as coupon_ready;
