-- 싱글 무한모드 최고 층수 순위 (2026-12-12 원더 "연습모드를 싱글모드 개념으로 변경 · 최고 층수 랭크 적용").
-- docs/systems/solo_endless.md 2절. scores 에 mode 'single' 을 받아들이고 순위 함수 하나를 더한다.
-- 지우는 데이터는 없다. 몇 번 실행해도 같다. schema.sql 의 같은 절과 같은 내용이다.
begin;

alter table public.scores drop constraint if exists scores_mode_check;
alter table public.scores add constraint scores_mode_check check (mode in ('endless', 'classic', 'single'));

create or replace function public.scores_guard() returns trigger
language plpgsql as $$
declare cur int := public.week_id();
begin
	new.user_id := auth.uid();
	new.updated_at := now();
	new.name := left(coalesce(new.name, ''), 24);
	new.cat := left(coalesce(new.cat, ''), 32);

	-- 누적(-1) 이거나 지금 주차만 받는다 (시계 오차 여유로 직전 주까지 허용).
	if new.week_id <> -1 and new.week_id not between cur - 1 and cur then
		raise exception 'bad week_id %', new.week_id;
	end if;

	-- 'single' = 싱글 무한모드 최고 층수 (2026-12-12) — 시즌 보드만. 주간 보드에 들어가면 주간 상금이 나간다.
	if new.mode = 'single' and new.week_id <> -1 then
		raise exception 'single has no weekly board';
	end if;
	if new.mode in ('endless', 'single') and new.value > 5000 then
		raise exception 'value out of range';
	elsif new.mode = 'classic' and new.value > 100000000 then
		raise exception 'value out of range';
	end if;

	-- 리플레이는 누적(시즌) 행과 주간 행 모두에 붙인다 (2026-12-08, 주간 랭킹 ▶). 작을 때만.
	-- 주간 행은 아래 cron 이 8주 뒤 치운다. 운영 서버 반영: ops/weekly_replay.sql
	if new.replay is not null and length(new.replay) > 90000 then
		new.replay := null;
	end if;

	-- 이전 기록보다 낮은 제출은 조용히 무시한다 (스팀 리더보드의 keep_best 와 같다).
	if tg_op = 'UPDATE' and new.value <= old.value then
		return old;
	end if;
	return new;
end $$;


-- 상위 p_top 명 + 내 위아래 p_near 명만 돌려준다. 같은 층이면 먼저 세운 사람이 위.
--   {"total","me":{"rank","floors"},"rows":[{"rank","id","name","cat","floors"}, ...]}
create or replace function public.solo_rank_board(p_top int default 10, p_near int default 10)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
	top_n int := greatest(1, least(coalesce(p_top, 10), 50));
	near  int := greatest(0, least(coalesce(p_near, 10), 20));
	me    uuid := auth.uid();
	out   jsonb;
begin
	if me is null then
		raise exception 'not signed in';
	end if;
	with ranked as (
		select user_id, value, name, cat,
			row_number() over (order by value desc, updated_at asc, user_id) as rnk
		from public.scores where mode = 'single' and week_id = -1 and value > 0
	), mine as (
		select coalesce((select r.rnk from ranked r where r.user_id = me), 0) as rnk,
			coalesce((select r.value from ranked r where r.user_id = me), 0) as floors
	)
	select jsonb_build_object(
		'total', (select count(*) from ranked),
		'me', (select jsonb_build_object('rank', m.rnk, 'floors', m.floors) from mine m),
		'rows', coalesce((
			select jsonb_agg(jsonb_build_object('rank', r.rnk, 'id', r.user_id, 'floors', r.value,
					'name', coalesce(nullif(p.name, ''), r.name), 'cat', coalesce(nullif(p.cat, ''), r.cat))
				order by r.rnk)
			from ranked r
			cross join mine m
			left join public.profiles p on p.user_id = r.user_id
			where r.rnk <= top_n or (m.rnk > 0 and abs(r.rnk - m.rnk) <= near)), '[]'::jsonb))
	into out;
	return out;
end $$;
revoke execute on function public.solo_rank_board(int, int) from public, anon;
grant execute on function public.solo_rank_board(int, int) to authenticated;

commit;

-- 확인: 제약 1줄 · 함수 1줄
select conname as name, pg_get_constraintdef(oid) as def from pg_constraint where conname = 'scores_mode_check'
union all
select proname, pg_get_function_arguments(oid) from pg_proc where proname = 'solo_rank_board';
