-- 멀티 순위 요약표 (2026-12-15 원더 "1,2 개선 적용해줘" — docs/systems/ranking.md 7절).
-- 예전 multi_week_last(w) 는 순위 창을 열 때마다 그 기간의 대전 기록(battle_settled)과 협동 기록(coop_trophy_log)을
-- 전부 훑어 사람마다 마지막 트로피·판 수를 셌다. 판이 쌓일수록 느려진다.
-- 이제는 판 기록이 들어올 때 트리거가 요약표 multi_week_stats(기간 · 사람마다 한 줄)를 고치고,
-- multi_week_last(w) 는 그 표를 읽기만 한다 — battle_rank_board · battle_settle_week 는 그대로(같은 결과).
-- 먼저 ops/biweekly.sql (week_id · week_period) 이 적용돼 있어야 한다. 여러 번 실행해도 된다(요약표는 기록에서 다시 만든다).

begin;

-- 1) 요약표 ---------------------------------------------------------------------------------------------
create table if not exists public.multi_week_stats (
	week_id      int         not null,  -- 기간 번호 = week_id(판 끝난 시각)
	user_id      uuid        not null references auth.users(id) on delete cascade,
	trophy       int         not null,  -- 그 기간 마지막 판 뒤 트로피
	last_at      timestamptz not null,  -- 그 기간 마지막 판 시각 (동점 순서)
	games        int         not null default 0,
	battle_games int         not null default 0,
	coop_games   int         not null default 0,
	primary key (week_id, user_id)
);
create index if not exists multi_week_stats_rank_idx on public.multi_week_stats (week_id, trophy desc, last_at);
alter table public.multi_week_stats enable row level security;  -- 정책 없음: 앱은 직접 못 읽고 함수만 읽는다

-- 2) 판 기록 한 줄을 요약표에 더한다 ----------------------------------------------------------------------
create or replace function public.multi_week_note(p_user uuid, p_trophy int, p_at timestamptz, p_kind text)
returns void language sql security definer set search_path = public as $$
	insert into public.multi_week_stats as s (week_id, user_id, trophy, last_at, games, battle_games, coop_games)
	values (public.week_id(p_at), p_user, p_trophy, p_at, 1,
		case when p_kind = 'b' then 1 else 0 end, case when p_kind = 'c' then 1 else 0 end)
	on conflict (week_id, user_id) do update set
		trophy       = case when excluded.last_at >= s.last_at then excluded.trophy else s.trophy end,
		last_at      = greatest(s.last_at, excluded.last_at),
		games        = s.games + 1,
		battle_games = s.battle_games + excluded.battle_games,
		coop_games   = s.coop_games + excluded.coop_games;
$$;
revoke execute on function public.multi_week_note(uuid, int, timestamptz, text) from public, anon, authenticated;

create or replace function public.multi_week_on_battle()
returns trigger language plpgsql security definer set search_path = public as $$
begin
	perform public.multi_week_note(new.user_id, new.trophy, new.created_at, 'b');
	return new;
end $$;

create or replace function public.multi_week_on_coop()
returns trigger language plpgsql security definer set search_path = public as $$
begin
	perform public.multi_week_note(new.user_id, new.trophy, new.created_at, 'c');
	return new;
end $$;

-- 3) 트리거 걸기 + 기존 기록으로 요약표 다시 만들기 (그동안 새 판 기록이 끼어들지 않게 잠근다) ----------------
lock table public.battle_settled, public.coop_trophy_log in share row exclusive mode;

drop trigger if exists multi_week_stats_battle on public.battle_settled;
create trigger multi_week_stats_battle after insert on public.battle_settled
	for each row execute function public.multi_week_on_battle();

drop trigger if exists multi_week_stats_coop on public.coop_trophy_log;
create trigger multi_week_stats_coop after insert on public.coop_trophy_log
	for each row execute function public.multi_week_on_coop();

delete from public.multi_week_stats;
insert into public.multi_week_stats (week_id, user_id, trophy, last_at, games, battle_games, coop_games)
select public.week_id(g.created_at), g.user_id,
	(array_agg(g.trophy order by g.created_at desc))[1], max(g.created_at),
	count(*), count(*) filter (where g.kind = 'b'), count(*) filter (where g.kind = 'c')
from (
	select user_id, trophy, created_at, 'b' as kind from public.battle_settled
	union all
	select user_id, trophy, created_at, 'c' from public.coop_trophy_log
) g
group by 1, 2;

-- 4) 순위·정산이 읽는 함수를 요약표 읽기로 (모양 그대로) -----------------------------------------------------
create or replace function public.multi_week_last(w int)
returns table (user_id uuid, trophy int, last_at timestamptz, games bigint, battle_games bigint, coop_games bigint)
language sql stable security definer set search_path = public as $$
	select s.user_id, s.trophy, s.last_at, s.games::bigint, s.battle_games::bigint, s.coop_games::bigint
	from public.multi_week_stats s
	where s.week_id = public.week_period(w);
$$;
revoke execute on function public.multi_week_last(int) from public, anon, authenticated;

commit;

-- 확인: 이번 기간 요약표 줄 수 · 5판 이상 줄 수 · 트리거 2개
select (select count(*) from public.multi_week_stats where week_id = public.week_id()) this_period_rows,
	(select count(*) from public.multi_week_last(public.week_id()) where games >= 5) ranked_rows,
	(select count(*) from pg_trigger where tgname like 'multi_week_stats_%') triggers;
