-- ⚠ 대체됨 (2026-12-09 오후): ops/multi_rank.sql 이 협동 따로 순위·주간 보상을 없애고 coop_submit 을 바꿨다.
--   이 파일을 다시 실행하지 말 것(옛 coop_submit·협동 cron 이 되살아난다).
-- 협동 랭킹 · 트로피 · 주간 보상 (2026-12-09, 원더: "대전, 협동은 각 멀티플레이 진입 화면으로. 각 모드별로 랭킹을
-- 관리" → 수정 "대전과 협동은 하나의 탭에서 관리. 트로피는 함께 쓰고 랭크는 나눠져. 보상도 따로").
-- docs/systems/coop.md 8절. 값은 Claude 제안(원더 확인 전):
--   · 순위 = 이번 주 팀 최고 층수, 같으면 먼저 낸 사람. 주는 대전·주간 랭킹과 같은 week_id()(월요일 0시 KST).
--   · 트로피 = 대전과 같은 battle_trophies.trophy 를 함께 쓴다. 협동 판은 오르기만 한다: 층수 ÷ 6(내림), 25 까지,
--     하루(KST) 앞 5판까지만. 대전 순위(battle_settled 기준)·대전 주간 보상에는 들어가지 않는다 — 순위는 따로.
--   · 주간 보상 = 대전과 따로. 그 주 3판 이상 친 사람 50위까지 골드·캔 (coop_rank_prize).
-- 대전 순위(battle_rank_board)와 같게 상위 p_top 명 + 내 위아래 p_near 명만 돌려준다 — 전체 목록은 앱으로 내려가지 않는다.
-- scores 표(혼자 판 랭킹)는 쓰지 않는다: settle_week 가 그 표의 모든 모드에 주간 골드·캔 상금을 만들기 때문.
-- 값은 mobile/coop/coop_rules.gd 의 TROPHY_* · RANK_PRIZES · RANK_TOP · RANK_MIN_RUNS 와 같아야 한다.
-- 이 스크립트는 schema.sql "협동 랭킹" 절과 같다. 몇 번 실행해도 같다.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run.

create table if not exists public.coop_scores (
	user_id     uuid not null references auth.users(id) on delete cascade,
	week_id     int  not null,
	floors      int  not null default 0 check (floors >= 0 and floors <= 5000),
	runs        int  not null default 0,
	name        text not null default '',
	cat         text not null default '',
	trophy_day  int  not null default 0,  -- 트로피를 센 날(KST 날짜 번호) — 주는 KST 0시에 바뀌므로 한 주 행 안에 든다
	trophy_runs int  not null default 0,  -- 그날 트로피를 받은 판 수
	updated_at  timestamptz not null default now(),
	primary key (user_id, week_id)
);
alter table public.coop_scores add column if not exists trophy_day int not null default 0;
alter table public.coop_scores add column if not exists trophy_runs int not null default 0;

create index if not exists coop_scores_board_idx
	on public.coop_scores (week_id, floors desc, updated_at);

-- 쓰기·읽기 정책은 없다 — 아래 함수만 쓴다.
alter table public.coop_scores enable row level security;

-- 협동 한 판의 트로피 (층수 → 0~25). 앱 coop_rules.gd trophy_for() 와 같다.
create or replace function public.coop_trophy(f int)
returns int language sql immutable as $$
	select greatest(0, least(coalesce(f, 0) / 6, 25));
$$;

-- 판 끝: 이번 주 행에 판 수를 하나 더하고, 층수는 더 높을 때만 바꾼다(그때 시각도).
-- 그날 앞 5판이면 트로피(대전과 함께 쓰는 battle_trophies)를 올린다. 돌려줌: {"trophy": 지금 트로피, "delta": 올린 만큼}.
drop function if exists public.coop_submit(int, text, text);
create or replace function public.coop_submit(p_floors int, p_name text, p_cat text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	f     int := greatest(0, least(coalesce(p_floors, 0), 5000));
	me    uuid := auth.uid();
	today int := floor((extract(epoch from now()) + 9 * 3600) / 86400)::int;
	used  int;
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
	select case when trophy_day = today then trophy_runs else 0 end into used
		from public.coop_scores where user_id = me and week_id = public.week_id();
	if coalesce(used, 0) < 5 then
		d := public.coop_trophy(f);
		update public.coop_scores set trophy_day = today, trophy_runs = coalesce(used, 0) + 1
			where user_id = me and week_id = public.week_id();
	end if;
	insert into public.battle_trophies (user_id, trophy, best, name, cat)
		values (me, 1000 + d, 1000 + d, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set
		trophy = public.battle_trophies.trophy + d,
		best = greatest(public.battle_trophies.best, public.battle_trophies.trophy + d),
		updated_at = case when d > 0 then now() else public.battle_trophies.updated_at end
	returning trophy into t;
	return jsonb_build_object('trophy', t, 'delta', d);
end $$;

revoke execute on function public.coop_submit(int, text, text) from public, anon;
grant execute on function public.coop_submit(int, text, text) to authenticated;

-- 순위판. 돌려줌(JSON):
--   {"week", "total": 순위에 든 사람 수,
--    "me": {"rank": 내 순위(없으면 0), "floors": 이번 주 내 최고, "runs": 이번 주 판 수},
--    "rows": [{"rank","id","name","cat","floors","runs"}, ...]  -- 상위 p_top + 내 위아래 p_near, 순위 순}
--   p_top 은 1~50, p_near 는 0~20 으로 자른다. 1층 이상만 순위에 든다.
create or replace function public.coop_rank_board(p_top int default 10, p_near int default 10)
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
	with ranked as (
		select user_id, floors, runs, name, cat,
			row_number() over (order by floors desc, updated_at asc) as rnk
		from public.coop_scores where week_id = w and floors > 0
	), mine as (
		select coalesce((select r.rnk from ranked r where r.user_id = me), 0) as rnk,
			coalesce((select c.floors from public.coop_scores c where c.user_id = me and c.week_id = w), 0) as floors,
			coalesce((select c.runs from public.coop_scores c where c.user_id = me and c.week_id = w), 0) as runs
	)
	select jsonb_build_object(
		'week', w,
		'total', (select count(*) from ranked),
		'me', (select jsonb_build_object('rank', m.rnk, 'floors', m.floors, 'runs', m.runs) from mine m),
		'rows', coalesce((
			select jsonb_agg(jsonb_build_object(
					'rank', r.rnk, 'id', r.user_id, 'floors', r.floors, 'runs', r.runs,
					'name', r.name, 'cat', r.cat)
				order by r.rnk)
			from ranked r
			cross join mine m
			where r.rnk <= top_n or (m.rnk > 0 and abs(r.rnk - m.rnk) <= near)), '[]'::jsonb))
	into out;
	return out;
end $$;

revoke execute on function public.coop_rank_board(int, int) from public, anon;
grant execute on function public.coop_rank_board(int, int) to authenticated;

-- 확인
select (select count(*) from pg_proc where proname in ('coop_submit', 'coop_rank_board')) as coop_fns,
	(select count(*) from public.coop_scores) as coop_rows;


-- ---------------------------------------------------------------------------
-- 협동 주간 순위 보상 — 대전 보상과 따로 (원더 "보상도 따로"). cron 이 지난주를 정산해 rewards 에
-- mode = 'coop' 행을 만들고 앱이 claim_coop_rewards() 로 받는다. 대상: 그 주 3판 이상, 1층 이상, 50위까지.
-- ---------------------------------------------------------------------------

-- 순위 → {골드, 캔}. 50위 밖은 {0, 0}.
create or replace function public.coop_rank_prize(rnk int)
returns int[] language sql immutable as $$
	select case
		when rnk < 1 then array[0, 0]
		when rnk <= 1 then array[1000, 20]
		when rnk <= 3 then array[700, 15]
		when rnk <= 10 then array[500, 10]
		when rnk <= 30 then array[300, 6]
		when rnk <= 50 then array[200, 3]
		else array[0, 0] end;
$$;

-- 주 w 를 정산한다. 같은 주를 두 번 돌려도 on conflict 로 한 번만 들어간다. 만든 행 수를 돌려준다.
create or replace function public.coop_settle_week(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	insert into public.rewards (user_id, week_id, mode, rank, gold, cans)
	select user_id, w, 'coop', rnk, (public.coop_rank_prize(rnk::int))[1], (public.coop_rank_prize(rnk::int))[2]
	from (
		select user_id, row_number() over (order by floors desc, updated_at asc) as rnk
		from public.coop_scores where week_id = w and floors > 0 and runs >= 3
	) t
	where rnk <= 50
	on conflict (user_id, week_id, mode) do nothing;
	get diagnostics n = row_count;
	return n;
end $$;

-- 내 미청구 협동 순위 보상을 받는다 — [{week, rank, gold, cans}, ...] (없으면 []).
create or replace function public.claim_coop_rewards()
returns json language plpgsql security definer set search_path = public as $$
declare out json;
begin
	with c as (
		update public.rewards set claimed_at = now()
		where user_id = auth.uid() and claimed_at is null and mode = 'coop'
		returning week_id, rank, gold, cans
	)
	select coalesce(json_agg(json_build_object(
			'week', week_id, 'rank', rank, 'gold', gold, 'cans', cans) order by week_id), '[]'::json)
		into out from c;
	return out;
end $$;

-- 혼자 판 상금 받기(claim_rewards)는 대전·협동 행을 건드리지 않는다.
create or replace function public.claim_rewards()
returns json language plpgsql security definer set search_path = public as $$
declare out json;
begin
	with c as (
		update public.rewards set claimed_at = now()
		where user_id = auth.uid() and claimed_at is null and mode not in ('battle', 'coop')
		returning gold, cans
	)
	select json_build_object(
			'gold', coalesce(sum(gold), 0), 'cans', coalesce(sum(cans), 0))
		into out from c;
	return out;
end $$;

revoke execute on function public.coop_settle_week(int) from public, anon, authenticated;
revoke execute on function public.coop_rank_prize(int) from public, anon;
revoke execute on function public.coop_trophy(int) from public, anon;
grant execute on function public.claim_coop_rewards() to authenticated;

-- 주 flip(일요일 15:00 UTC = 월요일 00:00 KST) 직후, 대전 정산(15:06) 다음에 돈다.
select cron.unschedule('cattris-coop-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-coop-weekly-settle');
select cron.schedule('cattris-coop-weekly-settle', '7 15 * * 0',
	$$ select public.coop_settle_week(public.week_id() - 1) $$);
