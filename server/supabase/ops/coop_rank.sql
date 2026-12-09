-- 협동 랭킹 (2026-12-09, 원더: "대전, 협동은 각 멀티플레이 진입 화면으로. 각 모드별로 랭킹을 관리").
-- docs/systems/coop.md 8절. 기준(Claude 제안, 원더 확인 전): 이번 주 팀 최고 층수, 같으면 먼저 낸 사람.
-- 주는 대전·주간 랭킹과 같은 week_id()(월요일 0시 KST). 보상은 없다 — 순위만 본다.
-- 대전 순위(battle_rank_board)와 같게 상위 p_top 명 + 내 위아래 p_near 명만 돌려준다 — 전체 목록은 앱으로 내려가지 않는다.
-- scores 표(혼자 판 랭킹)는 쓰지 않는다: settle_week 가 그 표의 모든 모드에 주간 골드·캔 상금을 만들기 때문.
-- 이 스크립트는 schema.sql "협동 랭킹" 절과 같다. 몇 번 실행해도 같다.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run.

create table if not exists public.coop_scores (
	user_id    uuid not null references auth.users(id) on delete cascade,
	week_id    int  not null,
	floors     int  not null default 0 check (floors >= 0 and floors <= 5000),
	runs       int  not null default 0,
	name       text not null default '',
	cat        text not null default '',
	updated_at timestamptz not null default now(),
	primary key (user_id, week_id)
);

create index if not exists coop_scores_board_idx
	on public.coop_scores (week_id, floors desc, updated_at);

-- 쓰기·읽기 정책은 없다 — 아래 두 함수만 쓴다.
alter table public.coop_scores enable row level security;

-- 판 끝: 이번 주 행에 판 수를 하나 더하고, 층수는 더 높을 때만 바꾼다(그때 시각도).
create or replace function public.coop_submit(p_floors int, p_name text, p_cat text)
returns void language plpgsql security definer set search_path = public as $$
declare f int := greatest(0, least(coalesce(p_floors, 0), 5000));
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	insert into public.coop_scores (user_id, week_id, floors, runs, name, cat)
		values (auth.uid(), public.week_id(), f, 1, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id, week_id) do update set
		runs = public.coop_scores.runs + 1,
		name = excluded.name,
		cat = excluded.cat,
		updated_at = case when excluded.floors > public.coop_scores.floors then now()
			else public.coop_scores.updated_at end,
		floors = greatest(public.coop_scores.floors, excluded.floors);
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
