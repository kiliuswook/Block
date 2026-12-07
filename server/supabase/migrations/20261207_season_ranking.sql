-- 2026-12-07 누적 랭킹 → 시즌 랭킹 (docs/systems/ranking.md 5절)
--
-- 운영 Supabase SQL Editor 에 이 파일을 통째로 붙여 한 번 실행한다.
-- 여러 번 실행해도 안전하다. schema.sql 에도 같은 내용이 들어가 있어
-- schema.sql 을 통째로 다시 돌려도 결과가 같다.
--
-- 보드 표식: scores.week_id 가
--   0 이상  → 그 주차의 주간 보드 (예전 그대로)
--   음수    → 시즌 보드. week_id = -(시즌 번호). 시즌 1 = -1.
-- 예전 "누적 보드"(week_id = -1)가 곧 시즌 1 이라 옮길 데이터가 없다 —
-- 기존 누적 기록이 그대로 시즌 1 기록이 된다.
--
-- 시즌 기간은 seasons 표의 행이 정한다(앱 업데이트 없이 바꿀 수 있다):
--   지금 시즌 끝을 당기거나 늦추기:
--     update public.seasons set ends_at = '2027-06-01 00:00+09' where id = 1;
--   다음 시즌을 미리 다른 길이로 넣기:
--     insert into public.seasons values (2, '2027-12-01 00:00+09', '2028-06-01 00:00+09');
-- 마지막 시즌이 끝났는데 다음 행이 없으면 ensure_season() 이 기본 길이
-- (12개월, 아래 season_default_len())로 다음 시즌 행을 자동으로 만든다.
-- 지난 시즌 행(scores 의 음수 week_id)은 지우지 않고 남는다.

-- ---------------------------------------------------------------------------
-- 시즌 표
-- ---------------------------------------------------------------------------
create table if not exists public.seasons (
	id        int primary key check (id >= 1),
	starts_at timestamptz not null,
	ends_at   timestamptz not null,
	check (ends_at > starts_at)
);

-- 시즌 1: 2026-12-01 00:00 KST ~ 2027-12-01 00:00 KST (12개월).
-- 클라이언트 오프라인 계산(core/autoload/ranks.gd SEASON_ANCHOR/SEASON_MONTHS)과 같은 값.
insert into public.seasons (id, starts_at, ends_at)
	values (1, '2026-12-01 00:00+09', '2027-12-01 00:00+09')
	on conflict (id) do nothing;

alter table public.seasons enable row level security;
drop policy if exists seasons_read on public.seasons;
create policy seasons_read on public.seasons
	for select to anon, authenticated using (true);

-- 다음 시즌을 자동으로 만들 때 쓰는 기본 길이.
create or replace function public.season_default_len()
returns interval language sql immutable as $$ select interval '12 months' $$;

-- 마지막 시즌이 끝났으면 다음 시즌 행을 (기본 길이로) 이어 붙인다.
create or replace function public.ensure_season()
returns void language plpgsql security definer set search_path = public as $$
declare last_row public.seasons%rowtype;
begin
	loop
		select * into last_row from public.seasons order by id desc limit 1;
		exit when not found or last_row.ends_at > now();
		insert into public.seasons (id, starts_at, ends_at)
			values (last_row.id + 1, last_row.ends_at,
					last_row.ends_at + public.season_default_len())
			on conflict (id) do nothing;
	end loop;
end $$;

-- ts 시각의 시즌 번호 (행이 없으면 1).
create or replace function public.season_id(ts timestamptz default now())
returns int language sql stable as $$
	select coalesce((select id from public.seasons where starts_at <= ts
			order by starts_at desc limit 1), 1);
$$;

-- 클라이언트가 랭킹을 열 때 부른다: {"id", "starts_at", "ends_at", "now"} (unix 초).
create or replace function public.current_season()
returns json language plpgsql security definer set search_path = public as $$
declare s public.seasons%rowtype;
begin
	perform public.ensure_season();
	select * into s from public.seasons where id = public.season_id();
	return json_build_object(
		'id', coalesce(s.id, 1),
		'starts_at', extract(epoch from s.starts_at)::bigint,
		'ends_at', extract(epoch from s.ends_at)::bigint,
		'now', extract(epoch from now())::bigint);
end $$;
grant execute on function public.current_season() to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 제출 검증 — 음수(시즌) 표식은 늘 지금 시즌으로 고쳐 쓴다.
-- 이미 설치된 앱(누적 = -1 로 올리는 판)도 시즌이 바뀐 뒤에는 그 시즌 보드로
-- 들어간다. 지난 시즌 보드는 아무도 더 쓸 수 없다.
-- ---------------------------------------------------------------------------
create or replace function public.scores_guard() returns trigger
language plpgsql as $$
declare cur int := public.week_id();
begin
	new.user_id := auth.uid();
	new.updated_at := now();
	new.name := left(coalesce(new.name, ''), 24);
	new.cat := left(coalesce(new.cat, ''), 32);

	if new.week_id < 0 then
		perform public.ensure_season();
		new.week_id := -public.season_id();
	-- 주간은 지금 주차만 받는다 (시계 오차 여유로 직전 주까지 허용).
	elsif new.week_id not between cur - 1 and cur then
		raise exception 'bad week_id %', new.week_id;
	end if;

	if new.mode = 'endless' and new.value > 5000 then
		raise exception 'value out of range';
	elsif new.mode = 'classic' and new.value > 100000000 then
		raise exception 'value out of range';
	end if;

	-- 리플레이는 시즌 보드 행에만, 그것도 작을 때만 붙인다.
	if new.replay is not null and (new.week_id >= 0 or length(new.replay) > 90000) then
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

-- 시즌이 바뀌는 날 다음 행이 미리 생기게 (하루 한 번, 00:10 KST).
select cron.unschedule('cattris-season-roll')
	where exists (select 1 from cron.job where jobname = 'cattris-season-roll');
select cron.schedule('cattris-season-roll', '10 15 * * *',
	$$ select public.ensure_season() $$);
