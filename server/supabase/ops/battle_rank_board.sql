-- 대전 순위 보기 (2026-12-08, 원더: "랭크모드 순위를 볼 수 있게. 전체 순위는 다 안 보여 주고 상위권과
-- 내 순위 위아래 10명 정도만"). docs/systems/battle.md 11절.
-- 순위는 주간 최종 랭킹 보상(battle_settle_week)과 같은 줄 세우기다: 이번 주 서버 판(battle_settled)을
-- 5판 이상 친 사람을 그 주 마지막 판 뒤 트로피 순(같으면 먼저 끝낸 사람)으로. 서버는 상위 p_top 명과
-- 내 위아래 p_near 명만 돌려준다 — 전체 목록은 앱으로 내려가지 않는다.
-- 이 스크립트는 schema.sql "대전 순위 보기" 절과 같다. 몇 번 실행해도 같다.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run.
-- 확인: 맨 아래 쿼리가 함수 1줄 · 이름 채운 수를 보여 준다.

-- 1) 순위 줄에 이름·냥이를 보이려고 battle_trophies.name/cat 을 채운다 (예전엔 비어 있었다).
--    대기열에 들어갈 때마다 그때 이름·냥이로 바꾼다 — 예전 함수에 update 한 줄만 더했다.
create or replace function public.battle_queue_join(p_name text, p_cat text)
returns void language plpgsql security definer set search_path = public as $$
declare t int;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	insert into public.battle_trophies (user_id) values (auth.uid()) on conflict (user_id) do nothing;
	update public.battle_trophies set name = left(coalesce(p_name, ''), 24),
		cat = left(coalesce(p_cat, ''), 32) where user_id = auth.uid();
	select bt.trophy into t from public.battle_trophies bt where bt.user_id = auth.uid();
	insert into public.battle_queue (user_id, trophy, name, cat)
		values (auth.uid(), t, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set trophy = excluded.trophy, name = excluded.name,
		cat = excluded.cat, joined_at = now(), match_id = null, seat = null;
end $$;

-- 이미 친 사람은 마지막 판의 이름·냥이로 한 번 채운다.
update public.battle_trophies bt set name = x.name, cat = x.cat
from (
	select distinct on (p.uid) p.uid, coalesce(m.names[p.i], '') as name, coalesce(m.cats[p.i], '') as cat
	from public.battle_matches m
	cross join lateral unnest(m.players) with ordinality as p(uid, i)
	order by p.uid, m.created_at desc
) x
where bt.user_id = x.uid and bt.name = '' and x.name <> '';

-- 2) 주별로 빨리 찾게.
create index if not exists battle_settled_time_idx on public.battle_settled (created_at);

-- 3) 순위판. 돌려줌(JSON):
--   {"week", "total": 순위에 든 사람 수, "min_games": 5,
--    "me": {"rank": 내 순위(없으면 0), "trophy", "games": 이번 주 판 수},
--    "rows": [{"rank","id","name","cat","trophy","games"}, ...]  -- 상위 p_top + 내 위아래 p_near, 순위 순}
--   p_top 은 1~50, p_near 는 0~20 으로 자른다.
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
		select distinct on (s.user_id) s.user_id, s.trophy, s.created_at as last_at,
			count(*) over (partition by s.user_id) as games
		from public.battle_settled s
		where s.created_at >= to_timestamp(w::bigint * 604800 + 313200)
			and public.week_id(s.created_at) = w
		order by s.user_id, s.created_at desc
	), ranked as (
		select user_id, trophy, games, row_number() over (order by trophy desc, last_at asc) as rnk
		from last_game where games >= 5
	), mine as (
		select coalesce((select r.rnk from ranked r where r.user_id = me), 0) as rnk,
			coalesce((select l.games from last_game l where l.user_id = me), 0) as games
	)
	select jsonb_build_object(
		'week', w,
		'total', (select count(*) from ranked),
		'min_games', 5,
		'me', (select jsonb_build_object('rank', m.rnk,
				'trophy', coalesce((select bt.trophy from public.battle_trophies bt where bt.user_id = me), 1000),
				'games', m.games) from mine m),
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

-- 확인
select (select count(*) from pg_proc where proname = 'battle_rank_board') as rank_board_fn,
	(select count(*) from public.battle_trophies where name <> '') as named_players,
	(select count(*) from public.battle_trophies) as all_players;
