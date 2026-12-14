-- 유저별 플레이·광고 기록 (2026-12-14, docs/systems/admin_tool.md 6절) — 운영 서버 SQL Editor 로 실행. 여러 번 돌려도 된다.
-- admin_tool.sql 과 짝: activity_touch·adm_guard·admin_excluded 를 쓰고, admin_tool.sql 의 adm_accounts() 는 play_log 를 본다.
-- 처음 깔 때 순서: admin_tool.sql(한 번이라도) → play_log.sql → admin_tool.sql 다시.
--
-- 원더 "유저별 지표를 추가해줘 — 하루 플레이 시간, 싱글/멀티 플레이 횟수 · 플레이에 사용한 캐릭터, 장비 · 광고(어떤 광고를 시청했는지)".
-- 앱이 판 끝(싱글·멀티)과 보상형 광고 결과를 모아 log_events() 로 보낸다. 이 기능이 든 앱 빌드부터 쌓인다.

-- 1) 표 -----------------------------------------------------------------------------------------
create table if not exists public.play_log (
	id      bigserial primary key,
	user_id uuid not null references auth.users(id) on delete cascade,
	at      timestamptz not null default now(),       -- 판이 끝난 시각(서버 시계, 앱이 늦게 보내면 ago 만큼 앞당김)
	mode    text not null check (mode in ('single', 'multi')),
	sec     int  not null default 0 check (sec between 0 and 86400),  -- 판 시간(초, 일시정지 뺀 실제 플레이)
	floors  int  not null default 0 check (floors between 0 and 100000),
	place   int  not null default 0 check (place between 0 and 8),    -- 멀티 순위 (싱글 0)
	humans  int  not null default 0 check (humans between 0 and 8),   -- 멀티 사람 수 (나 포함, AI 판 1)
	cat     text not null default '' check (length(cat) <= 32),
	gear    text not null default '' check (length(gear) <= 32),      -- "<장비 id>:<단계>" · 맨손 ""
	ver     text not null default '' check (length(ver) <= 16)
);
create index if not exists play_log_user_idx on public.play_log (user_id, at desc);
create index if not exists play_log_at_idx on public.play_log (at);

create table if not exists public.ad_log (
	id        bigserial primary key,
	user_id   uuid not null references auth.users(id) on delete cascade,
	at        timestamptz not null default now(),
	placement text not null check (length(placement) <= 24),  -- gold2x · revive · free_gacha · free_gear · daily_can · levelup2x · more_plays
	result    text not null check (result in ('watched', 'failed', 'vip'))  -- 끝까지 봄 · 실패/닫음 · VIP 라 광고 없이
);
create index if not exists ad_log_user_idx on public.ad_log (user_id, at desc);
create index if not exists ad_log_at_idx on public.ad_log (at);

alter table public.play_log enable row level security;  -- 정책 없음: log_events · adm_* 함수로만
alter table public.ad_log enable row level security;

drop trigger if exists activity_play on public.play_log;
create trigger activity_play after insert on public.play_log
	for each row execute function public.activity_touch();
drop trigger if exists activity_ad on public.ad_log;
create trigger activity_ad after insert on public.ad_log
	for each row execute function public.activity_touch();

-- 2) 앱이 부른다 ------------------------------------------------------------------------------------
-- p_events = [{"t":"play","mode":"single","sec":312,"floors":88,"place":0,"humans":0,"cat":"cream","gear":"claw:2","ver":"0.1.0","ago":0},
--             {"t":"ad","placement":"revive","result":"watched","ago":3}]
-- ago = 몇 초 전 일인지(0~3일, 못 보내고 모아 둔 것). 한 번에 30개, 한 계정 하루 500줄까지(넘으면 버린다).
create or replace function public.log_events(p_events jsonb)
returns int language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); e jsonb; n int := 0; t timestamptz; used int;
begin
	if me is null or p_events is null or jsonb_typeof(p_events) <> 'array' then
		return 0;
	end if;
	used := (select count(*) from public.play_log where user_id = me and at > now() - interval '1 day')
		+ (select count(*) from public.ad_log where user_id = me and at > now() - interval '1 day');
	for e in select * from jsonb_array_elements(p_events) limit 30 loop
		exit when used + n >= 500;
		begin
			t := now() - make_interval(secs => greatest(0, least(coalesce((e ->> 'ago')::numeric, 0), 259200)));
			if e ->> 't' = 'play' and e ->> 'mode' in ('single', 'multi') then
				insert into public.play_log (user_id, at, mode, sec, floors, place, humans, cat, gear, ver)
				values (me, t, e ->> 'mode',
					greatest(0, least(coalesce((e ->> 'sec')::int, 0), 86400)),
					greatest(0, least(coalesce((e ->> 'floors')::int, 0), 100000)),
					greatest(0, least(coalesce((e ->> 'place')::int, 0), 8)),
					greatest(0, least(coalesce((e ->> 'humans')::int, 0), 8)),
					left(coalesce(e ->> 'cat', ''), 32), left(coalesce(e ->> 'gear', ''), 32), left(coalesce(e ->> 'ver', ''), 16));
				n := n + 1;
			elsif e ->> 't' = 'ad' and e ->> 'result' in ('watched', 'failed', 'vip') then
				insert into public.ad_log (user_id, at, placement, result)
				values (me, t, left(coalesce(e ->> 'placement', ''), 24), e ->> 'result');
				n := n + 1;
			end if;
		exception when others then
			null;  -- 이상한 줄 하나는 건너뛴다
		end;
	end loop;
	return n;
end $$;
revoke execute on function public.log_events(jsonb) from public, anon;
grant execute on function public.log_events(jsonb) to authenticated;

-- 3) 운영툴: 한 유저의 플레이·광고 -----------------------------------------------------------------
create or replace function public.adm_user_play(p_user uuid, p_days int default 30)
returns json language plpgsql stable security definer set search_path = public as $$
declare n int := least(greatest(coalesce(p_days, 30), 1), 180);
	since timestamptz := (((now() at time zone 'Asia/Seoul')::date - n + 1)::timestamp at time zone 'Asia/Seoul');
	res json;
begin
	perform public.adm_guard();
	select json_build_object(
		'days', (select coalesce(json_agg(x order by x.d desc), '[]'::json) from (
			select d, sum(single) single, sum(multi) multi, sum(sec) sec, sum(ads) ads from (
				select (at at time zone 'Asia/Seoul')::date d, (mode = 'single')::int single, (mode = 'multi')::int multi, sec, 0 ads
				from public.play_log where user_id = p_user and at >= since
				union all
				select (at at time zone 'Asia/Seoul')::date, 0, 0, 0, (result <> 'failed')::int
				from public.ad_log where user_id = p_user and at >= since
			) z group by d) x),
		'cats', (select coalesce(json_agg(x order by x.n desc), '[]'::json) from (
			select cat, count(*) n, sum(sec) sec from public.play_log where user_id = p_user and at >= since group by cat) x),
		'gear', (select coalesce(json_agg(x order by x.n desc), '[]'::json) from (
			select gear, count(*) n, sum(sec) sec from public.play_log where user_id = p_user and at >= since group by gear) x),
		'ads', (select coalesce(json_agg(x order by x.watched + x.vip desc), '[]'::json) from (
			select placement, count(*) filter (where result = 'watched') watched, count(*) filter (where result = 'vip') vip,
				count(*) filter (where result = 'failed') failed
			from public.ad_log where user_id = p_user and at >= since group by placement) x),
		'recent_plays', (select coalesce(json_agg(x order by x.at desc), '[]'::json) from (
			select at, mode, sec, floors, place, humans, cat, gear, ver from public.play_log
			where user_id = p_user order by at desc limit 40) x),
		'recent_ads', (select coalesce(json_agg(x order by x.at desc), '[]'::json) from (
			select at, placement, result from public.ad_log where user_id = p_user order by at desc limit 40) x),
		'first_log', (select min(at) from public.play_log where user_id = p_user)
	) into res;
	return res;
end $$;

-- 4) 운영툴: 전체 플레이·광고 지표 -----------------------------------------------------------------
create or replace function public.adm_play_metrics(p_days int default 30)
returns json language plpgsql stable security definer set search_path = public as $$
declare n int := least(greatest(coalesce(p_days, 30), 7), 180);
	today date := (now() at time zone 'Asia/Seoul')::date;
	since timestamptz := ((today - n + 1)::timestamp at time zone 'Asia/Seoul');
	res json;
begin
	perform public.adm_guard();
	with days as (
		select generate_series(today - n + 1, today, interval '1 day')::date d
	), pl as (
		select (at at time zone 'Asia/Seoul')::date d,
			count(*) filter (where mode = 'single') single, count(*) filter (where mode = 'multi') multi,
			sum(sec) sec, count(distinct user_id) players
		from public.play_log p where at >= since
			and not exists (select 1 from public.admin_excluded x where x.user_id = p.user_id) group by 1
	), ad as (
		select (at at time zone 'Asia/Seoul')::date d, count(*) filter (where result = 'watched') watched
		from public.ad_log a where at >= since
			and not exists (select 1 from public.admin_excluded x where x.user_id = a.user_id) group by 1
	)
	select json_build_object(
		'since', (select min(at) from public.play_log),
		'daily', (select json_agg(json_build_object('d', days.d,
				'single', coalesce(pl.single, 0), 'multi', coalesce(pl.multi, 0),
				'sec', coalesce(pl.sec, 0), 'players', coalesce(pl.players, 0),
				'avg_min', case when coalesce(pl.players, 0) > 0 then round(pl.sec / 60.0 / pl.players, 1) else 0 end,
				'ads', coalesce(ad.watched, 0)) order by days.d)
			from days left join pl on pl.d = days.d left join ad on ad.d = days.d),
		'cats', (select coalesce(json_agg(x order by x.n desc), '[]'::json) from (
			select cat, count(*) n, count(distinct user_id) users from public.play_log p where at >= since
			and not exists (select 1 from public.admin_excluded x where x.user_id = p.user_id) group by cat order by 2 desc limit 30) x),
		'gear', (select coalesce(json_agg(x order by x.n desc), '[]'::json) from (
			select split_part(gear, ':', 1) gear, count(*) n, count(distinct user_id) users from public.play_log
			where at >= since and not exists (select 1 from public.admin_excluded x where x.user_id = play_log.user_id) group by 1 order by 2 desc limit 20) x),
		'ads', (select coalesce(json_agg(x order by x.watched desc), '[]'::json) from (
			select placement, count(*) filter (where result = 'watched') watched, count(*) filter (where result = 'vip') vip,
				count(*) filter (where result = 'failed') failed, count(distinct user_id) filter (where result = 'watched') users
			from public.ad_log a where at >= since
			and not exists (select 1 from public.admin_excluded x where x.user_id = a.user_id) group by placement) x)
	) into res;
	return res;
end $$;

revoke execute on function public.adm_user_play(uuid, int) from public, anon;
revoke execute on function public.adm_play_metrics(int) from public, anon;
grant execute on function public.adm_user_play(uuid, int) to authenticated;
grant execute on function public.adm_play_metrics(int) to authenticated;

-- 확인
select to_regclass('public.play_log') is not null as play_log, to_regclass('public.ad_log') is not null as ad_log,
	(select count(*) from pg_proc where proname in ('log_events', 'adm_user_play', 'adm_play_metrics')) as fns;
