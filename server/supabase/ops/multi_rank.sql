-- 멀티 순위 하나로 · 협동 트로피 오르내림 (2026-12-09, 원더: "협동모드 순위 개념을 개선해줘. 4인이 함께하는데
-- 최고층수로만 하면 4인 모두가 동일 등수가 돼. 협동모드에서도 트로피 점수 개념으로 … 대전/협동을 하나의
-- 순위(트로피점수)를 함께 표현"). docs/systems/coop.md 8절 · battle.md 11절. ops/coop_rank.sql 을 대신한다.
-- 값은 Claude 제안(원더 확인 전) — mobile/coop/coop_rules.gd 의 TROPHY_* 와 같아야 한다:
--   · 협동 한 판 트로피 = 팀 몫 + 팀 안 내 순위 몫.
--       팀 몫 = clamp(round((팀 층수 − 목표 층수) / 3), −10, +10), 목표 층수 = 30 + (내 트로피 − 1000) / 20 (1000 아래는 30).
--       팀 안 순위 = 판 동안 내 냥이가 가장 높이 오른 층 순(같으면 덜 쓰러진 쪽) → 1~4위 [+8, +3, −3, −8].
--       브론즈(1200 미만)는 잃을 때만 절반, 0 아래로 안 내려감. 앞 판과 45초 안이면 0(같은 판을 두 번 내지 못하게).
--   · 순위 하나 = 대전과 같은 battle_trophies.trophy. 이번 주 대전 판(battle_settled) + 협동 판(coop_trophy_log)을
--     합쳐 5판 이상 친 사람을 그 주 마지막 판 뒤 트로피 순으로(같으면 먼저 끝낸 사람).
--   · 주간 보상 하나 = 대전 주간 최종 랭킹 보상(battle_rank_prize · 카드 + 캔)을 이 순위로. 협동 따로 보상·순위는 없앤다
--     (coop_settle_week 예약·coop_rank_board·claim_coop_rewards·coop_rank_prize·coop_trophy).
-- 이 스크립트는 schema.sql "멀티 순위" 절과 같다. 몇 번 실행해도 같다.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run. 확인: 맨 아래 쿼리.

-- 1) 협동 판 트로피 기록 — 대전의 battle_settled 와 같은 몫(순위·주간 보상의 판 수·주 끝 트로피).
create table if not exists public.coop_trophy_log (
	id         bigserial primary key,
	user_id    uuid not null references auth.users(id) on delete cascade,
	floors     int  not null,
	place      int  not null,
	delta      int  not null,
	trophy     int  not null,
	created_at timestamptz not null default now()
);
create index if not exists coop_trophy_log_user_idx on public.coop_trophy_log (user_id, created_at desc);
create index if not exists coop_trophy_log_time_idx on public.coop_trophy_log (created_at);
alter table public.coop_trophy_log enable row level security;
drop policy if exists coop_trophy_log_read on public.coop_trophy_log;
create policy coop_trophy_log_read on public.coop_trophy_log
	for select to authenticated using (user_id = auth.uid());

-- 2) 협동 한 판 트로피 증감 — coop_rules.gd trophy_delta() 와 같은 식.
create or replace function public.coop_delta(mine int, f int, p_place int)
returns int language plpgsql immutable as $$
declare
	goal int := 30 + greatest(0, coalesce(mine, 1000) - 1000) / 20;
	team int := greatest(-10, least(10, round((coalesce(f, 0) - goal) / 3.0)::int));
	d    int := team + (array[8, 3, -3, -8])[greatest(1, least(4, coalesce(p_place, 4)))];
begin
	if d < 0 and coalesce(mine, 1000) < 1200 then
		d := trunc(d / 2.0)::int;
	end if;
	return greatest(d, -greatest(coalesce(mine, 0), 0));
end $$;

-- 3) 판 끝: 이번 주 협동 최고 층(기록용)을 남기고, 트로피를 올리거나 내린다.
--    돌려줌: {"trophy": 지금 트로피, "delta": 바뀐 만큼}.
drop function if exists public.coop_submit(int, text, text);
create or replace function public.coop_submit(p_floors int, p_place int, p_name text, p_cat text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	f     int := greatest(0, least(coalesce(p_floors, 0), 5000));
	pl    int := greatest(1, least(coalesce(p_place, 4), 4));
	me    uuid := auth.uid();
	cur   int;
	d     int := 0;
	t     int;
begin
	if me is null then
		raise exception 'not signed in';
	end if;
	insert into public.coop_scores (user_id, week_id, floors, runs, name, cat)
		values (me, public.week_id(), f, 1, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id, week_id) do update set
		runs = public.coop_scores.runs + 1,
		name = excluded.name,
		cat = excluded.cat,
		updated_at = case when excluded.floors > public.coop_scores.floors then now()
			else public.coop_scores.updated_at end,
		floors = greatest(public.coop_scores.floors, excluded.floors);
	insert into public.battle_trophies (user_id, name, cat)
		values (me, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set name = excluded.name, cat = excluded.cat;
	select bt.trophy into cur from public.battle_trophies bt where bt.user_id = me for update;
	if not exists (select 1 from public.coop_trophy_log l
			where l.user_id = me and l.created_at > now() - interval '45 seconds') then
		d := public.coop_delta(cur, f, pl);
	end if;
	t := greatest(cur + d, 0);
	update public.battle_trophies set trophy = t, best = greatest(best, t),
		updated_at = case when d <> 0 then now() else updated_at end
		where user_id = me;
	insert into public.coop_trophy_log (user_id, floors, place, delta, trophy)
		values (me, f, pl, t - cur, t);
	return jsonb_build_object('trophy', t, 'delta', t - cur);
end $$;
revoke execute on function public.coop_submit(int, int, text, text) from public, anon;
grant execute on function public.coop_submit(int, int, text, text) to authenticated;

-- 4) 이번 주 멀티 판(대전 + 협동) — 사람마다 판 수 · 마지막 판 뒤 트로피 · 그 시각.
create or replace function public.multi_week_last(w int)
returns table (user_id uuid, trophy int, last_at timestamptz, games bigint, battle_games bigint, coop_games bigint)
language sql stable security definer set search_path = public as $$
	with g as (
		select s.user_id, s.trophy, s.created_at, 'b' as kind from public.battle_settled s
		where s.created_at >= to_timestamp(w::bigint * 604800 + 313200)
			and s.created_at < to_timestamp((w::bigint + 1) * 604800 + 313200)
		union all
		select l.user_id, l.trophy, l.created_at, 'c' from public.coop_trophy_log l
		where l.created_at >= to_timestamp(w::bigint * 604800 + 313200)
			and l.created_at < to_timestamp((w::bigint + 1) * 604800 + 313200)
	)
	select distinct on (g.user_id) g.user_id, g.trophy, g.created_at,
		count(*) over (partition by g.user_id),
		count(*) filter (where g.kind = 'b') over (partition by g.user_id),
		count(*) filter (where g.kind = 'c') over (partition by g.user_id)
	from g
	order by g.user_id, g.created_at desc;
$$;
revoke execute on function public.multi_week_last(int) from public, anon, authenticated;

-- 5) 순위판 (이름은 그대로 battle_rank_board — 앱이 부르는 곳이 같다). 대전 + 협동 5판 이상 · 트로피 순.
--   {"week","total","min_games":5,"me":{"rank","trophy","games","battle","coop"},
--    "rows":[{"rank","id","name","cat","trophy","games"}, ...]}
create or replace function public.battle_rank_board(p_top int default 10, p_near int default 10)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
	w     int := public.week_id();
	top_n int := greatest(1, least(coalesce(p_top, 10), 50));
	near  int := greatest(0, least(coalesce(p_near, 10), 20));
	me    uuid := auth.uid();
	out   jsonb;
begin
	if me is null then
		raise exception 'not signed in';
	end if;
	with last_game as (
		select * from public.multi_week_last(w)
	), ranked as (
		select user_id, trophy, games, row_number() over (order by trophy desc, last_at asc) as rnk
		from last_game where games >= 5
	), mine as (
		select coalesce((select r.rnk from ranked r where r.user_id = me), 0) as rnk,
			coalesce((select l.games from last_game l where l.user_id = me), 0) as games,
			coalesce((select l.battle_games from last_game l where l.user_id = me), 0) as bg,
			coalesce((select l.coop_games from last_game l where l.user_id = me), 0) as cg
	)
	select jsonb_build_object(
		'week', w,
		'total', (select count(*) from ranked),
		'min_games', 5,
		'me', (select jsonb_build_object('rank', m.rnk,
				'trophy', coalesce((select bt.trophy from public.battle_trophies bt where bt.user_id = me), 1000),
				'games', m.games, 'battle', m.bg, 'coop', m.cg) from mine m),
		'rows', coalesce((
			select jsonb_agg(jsonb_build_object(
					'rank', r.rnk, 'id', r.user_id, 'trophy', r.trophy, 'games', r.games,
					'name', coalesce(nullif(bt.name, ''), (select sc.name from public.scores sc
						where sc.user_id = r.user_id and sc.name <> '' order by sc.updated_at desc limit 1), ''),
					'cat', coalesce(nullif(bt.cat, ''), ''))
				order by r.rnk)
			from ranked r
			cross join mine m
			left join public.battle_trophies bt on bt.user_id = r.user_id
			where r.rnk <= top_n or (m.rnk > 0 and abs(r.rnk - m.rnk) <= near)), '[]'::jsonb))
	into out;
	return out;
end $$;
revoke execute on function public.battle_rank_board(int, int) from public, anon;
grant execute on function public.battle_rank_board(int, int) to authenticated;

-- 6) 주간 최종 랭킹 보상도 같은 줄 세우기로 (카드 + 캔, battle_rank_prize 그대로).
create or replace function public.battle_settle_week(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	insert into public.rewards (user_id, week_id, mode, rank, gold, cans, cards)
	select user_id, w, 'battle', rnk, 0,
		(public.battle_rank_prize(rnk::int))[2], (public.battle_rank_prize(rnk::int))[1]
	from (
		select user_id, row_number() over (order by trophy desc, last_at asc) as rnk
		from public.multi_week_last(w) where games >= 5
	) t
	where rnk <= 50
	on conflict (user_id, week_id, mode) do nothing;
	get diagnostics n = row_count;
	return n;
end $$;
revoke execute on function public.battle_settle_week(int) from public, anon, authenticated;

-- 7) 협동 따로 순위·보상을 걷는다 (행을 지우지 않는다 — coop_scores 는 협동 최고 기록으로 남긴다).
select cron.unschedule('cattris-coop-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-coop-weekly-settle');
drop function if exists public.coop_settle_week(int);
drop function if exists public.coop_rank_board(int, int);
drop function if exists public.claim_coop_rewards();
drop function if exists public.coop_rank_prize(int);
drop function if exists public.coop_trophy(int);

-- 확인
select (select string_agg(proname, ',' order by proname) from pg_proc
		where proname in ('coop_submit', 'coop_delta', 'multi_week_last', 'battle_rank_board', 'battle_settle_week',
			'coop_settle_week', 'coop_rank_board', 'claim_coop_rewards', 'coop_rank_prize', 'coop_trophy')) as fns,
	(select pg_get_function_identity_arguments(oid) from pg_proc where proname = 'coop_submit') as submit_args,
	(select count(*) from cron.job where jobname = 'cattris-coop-weekly-settle') as coop_cron,
	(select count(*) from cron.job where jobname = 'cattris-battle-weekly-settle') as battle_cron,
	public.coop_delta(1000, 30, 1) as d_1000_30_p1,
	public.coop_delta(1000, 10, 4) as d_1000_10_p4,
	public.coop_delta(1600, 100, 2) as d_1600_100_p2,
	(select count(*) from public.coop_trophy_log) as log_rows;
