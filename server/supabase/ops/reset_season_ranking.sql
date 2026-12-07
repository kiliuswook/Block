-- 시즌 랭킹 초기화 (원더가 원할 때만 실행 — docs/systems/ranking.md 5절)
--
-- 모바일 앱의 "시즌 랭킹"은 서버의 누적 보드(scores.week_id = -1)다. 이 스크립트를
-- Supabase SQL Editor 에 통째로 붙여 한 번 Run 하면:
--   1) 지금 누적 보드 행(리플레이 포함)을 scores_archive 로 복사해 보관하고
--   2) 누적 보드 행을 지우고
--   3) 시즌 번호(rank_seasons)를 하나 올린다.
-- 앱은 랭킹을 받을 때 시즌 번호(rank_season() RPC)를 읽고, 번호가 오르면 기기에 둔
-- "이번 시즌 최고 기록"(GameState.season)을 0으로 비운다 — 그래서 예전 기록이 다시
-- 올라가 되살아나지 않는다. 주간 보드·주간 보상·세이브는 건드리지 않는다.
--
-- 한 트랜잭션이라 중간에 실패하면 아무것도 바뀌지 않는다. 처음 실행할 때 필요한
-- 표·함수도 여기서 만든다(미리 따로 실행할 SQL 은 없다).
--
-- ⚠ 이 스크립트가 들어간 앱(2026-12-07 이후 빌드)보다 예전 앱은 시즌 번호를 모른다.
--   그런 앱이 남아 있으면 다음 판 뒤나 앱을 켤 때 자기 최고 기록을 다시 올릴 수 있다.
--   초기화는 스토어 강제 업데이트 등으로 예전 앱이 거의 없어진 뒤에 하는 것이 안전하다.

begin;

-- 시즌 번호 — 행 하나 = 시즌 하나. 지금 시즌 = 가장 큰 id.
create table if not exists public.rank_seasons (
	id         int primary key check (id >= 1),
	started_at timestamptz not null default now()
);
-- 첫 실행이면 지금까지가 시즌 1 이다 (시작 시각은 기록 없음 → 가장 오래된 누적 행 시각).
insert into public.rank_seasons (id, started_at)
	select 1, coalesce((select min(updated_at) from public.scores where week_id = -1), now())
	where not exists (select 1 from public.rank_seasons);
alter table public.rank_seasons enable row level security;
drop policy if exists rank_seasons_read on public.rank_seasons;
create policy rank_seasons_read on public.rank_seasons
	for select to anon, authenticated using (true);

-- 앱이 읽는 지금 시즌 번호.
create or replace function public.rank_season()
returns int language sql stable security definer set search_path = public as $$
	select coalesce((select max(id) from public.rank_seasons), 1);
$$;
grant execute on function public.rank_season() to anon, authenticated;

-- 지난 시즌 보관 — 앱은 읽지 않는다(운영자만 SQL 로 본다).
create table if not exists public.scores_archive (
	season      int  not null,
	archived_at timestamptz not null default now(),
	user_id     uuid not null,
	mode        text not null,
	value       int  not null,
	name        text not null default '',
	cat         text not null default '',
	replay      text,
	updated_at  timestamptz not null,
	primary key (season, user_id, mode)
);
alter table public.scores_archive enable row level security;  -- 정책 없음 = 앱에서는 못 읽는다

-- 1) 보관
insert into public.scores_archive (season, user_id, mode, value, name, cat, replay, updated_at)
	select public.rank_season(), user_id, mode, value, name, cat, replay, updated_at
	from public.scores where week_id = -1
	on conflict (season, user_id, mode) do nothing;

-- 2) 누적(시즌) 보드 비우기
delete from public.scores where week_id = -1;

-- 3) 다음 시즌
insert into public.rank_seasons (id) values (public.rank_season() + 1);

commit;

-- 확인:
--   select * from public.rank_seasons order by id;
--   select season, mode, count(*) from public.scores_archive group by 1, 2 order by 1, 2;
--   select count(*) from public.scores where week_id = -1;   -- 0
