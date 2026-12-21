-- 시즌 번호 함수만 만들기 (2026-12-21 — 운영에 rank_season() 이 없어 앱의 시즌 번호 요청이 404 로 떨어지던 것)
--
-- reset_season_ranking.sql 의 앞부분(표·함수 만들기)만 떼어 낸 것이다. 기록을 지우거나 고치는 문은 없다:
-- delete · truncate · update · drop table 없음. 하는 일은
--   1) 시즌 번호 표 rank_seasons 를 만든다(이미 있으면 그대로)
--   2) 표가 비어 있을 때만 "지금까지 = 시즌 1" 한 줄을 넣는다(시작 시각 = 가장 오래된 시즌 보드 행 시각)
--   3) 앱이 읽기만 하도록 RLS + 읽기 정책
--   4) rank_season() 함수 + 실행 권한
-- 시즌 번호는 1 그대로라 앱이 기기 기록을 비우지 않는다(번호가 올라야 비운다). 여러 번 실행해도 같다.
-- 필요한 것: public.scores 표(운영에 이미 있다 — 시작 시각을 읽기만 한다). docs/systems/ranking.md 5절.

begin;

create table if not exists public.rank_seasons (
	id         int primary key check (id >= 1),
	started_at timestamptz not null default now()
);
insert into public.rank_seasons (id, started_at)
	select 1, coalesce((select min(updated_at) from public.scores where week_id = -1), now())
	where not exists (select 1 from public.rank_seasons);
alter table public.rank_seasons enable row level security;
drop policy if exists rank_seasons_read on public.rank_seasons;
create policy rank_seasons_read on public.rank_seasons
	for select to anon, authenticated using (true);

create or replace function public.rank_season()
returns int language sql stable security definer set search_path = public as $$
	select coalesce((select max(id) from public.rank_seasons), 1);
$$;
grant execute on function public.rank_season() to anon, authenticated;

commit;

-- 확인:
--   select public.rank_season();                         -- 1
--   select * from public.rank_seasons order by id;        -- 1줄 (id 1)
--   select count(*) from public.scores where week_id = -1; -- 실행 전과 같은 수
