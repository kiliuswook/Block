-- 주간 랭킹에도 리플레이 (2026-12-08, 원더).
-- 예전 scores_guard 는 week_id <> -1 (주간 행)의 replay 를 지웠다. 이 스크립트는 그 줄만 바꾼
-- 같은 함수로 다시 만든다 — 표·데이터·다른 함수는 건드리지 않는다. 몇 번 실행해도 같다.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run.
-- 확인: 맨 아래 쿼리가 true 면 반영된 것 (주간 행 replay 를 지우는 조건이 없어졌다).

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

	if new.mode = 'endless' and new.value > 5000 then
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

drop trigger if exists scores_guard on public.scores;
create trigger scores_guard before insert or update on public.scores
	for each row execute function public.scores_guard();

select position('new.week_id <> -1 or length(new.replay)' in pg_get_functiondef('public.scores_guard()'::regprocedure)) = 0
	as weekly_replay_allowed;
