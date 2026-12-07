-- Cat-Tris 모바일 백엔드 스키마 (Supabase / Postgres)
-- 클라이언트는 core/autoload/cloud.gd (autoload `Cloud`), 대시보드 절차는
-- docs/cloud_setup.md. Supabase SQL Editor 에 이 파일을 통째로 붙여 실행한다
-- (여러 번 실행해도 안전하게 짰다).
--
-- 신뢰 모델 = A안: 지갑(골드·키캡·레벨)은 클라이언트가 주인이고, 서버는
--   ① 랭킹 보드 ② 주간 정산 ③ 세이브 백업만 맡는다. 그래서 여기서 서버가
--   실제로 강제하는 것은 "내 행만 쓸 수 있다" + "주간 상금은 서버가 계산한
--   것만 받을 수 있다" 둘뿐이다. 결제를 붙여 B안(서버가 지갑의 주인)으로
--   올릴 때 늘어날 자리도 여기다.

create extension if not exists pg_cron;

-- ---------------------------------------------------------------------------
-- 주차 계산 — 클라이언트(core/autoload/ranks.gd)의 WEEK_ANCHOR/WEEK_LEN 과
-- 반드시 같은 값이어야 한다. 313200 = 월요일 1970-01-05 00:00 KST.
-- 주차는 **서버 시계**로 정해진다 (기기 시간을 돌려 주차를 넘길 수 없다).
-- ---------------------------------------------------------------------------
create or replace function public.week_id(ts timestamptz default now())
returns int language sql stable as $$
  select ((extract(epoch from ts)::bigint - 313200) / 604800)::int;
$$;


-- ---------------------------------------------------------------------------
-- 리더보드 — 보드 하나 = (mode, week_id) 한 쌍. week_id 음수가 시즌 보드
-- (-(시즌 번호), 시즌 1 = -1 = 예전 누적 보드)고 주간 보드는 그 주차 번호를 쓴다. 지난 주 보드는 밀어 옮기지 않고 그대로
-- 남으므로 롤오버 코드가 아예 없다.
-- ---------------------------------------------------------------------------
create table if not exists public.scores (
	user_id    uuid not null references auth.users(id) on delete cascade,
	mode       text not null check (mode in ('endless', 'classic')),
	week_id    int  not null,
	value      int  not null check (value >= 0),
	name       text not null default '',
	cat        text not null default '',
	replay     text,
	updated_at timestamptz not null default now(),
	primary key (user_id, mode, week_id)
);

create index if not exists scores_board_idx
	on public.scores (mode, week_id, value desc, updated_at);

-- 시즌 보드 (2026-12-07, migrations/20261207_season_ranking.sql 과 같은 내용).
-- week_id 음수 = 시즌 보드 -(시즌 번호), 예전 누적(-1)이 곧 시즌 1.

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

alter table public.scores enable row level security;

drop policy if exists scores_read on public.scores;
create policy scores_read on public.scores
	for select to authenticated using (true);

drop policy if exists scores_insert on public.scores;
create policy scores_insert on public.scores
	for insert to authenticated with check (user_id = auth.uid());

drop policy if exists scores_update on public.scores;
create policy scores_update on public.scores
	for update to authenticated
	using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists scores_delete on public.scores;
create policy scores_delete on public.scores
	for delete to authenticated using (user_id = auth.uid());


-- ---------------------------------------------------------------------------
-- 클라우드 세이브 — save.json 통째로 한 행. 충돌은 rev(단조 증가) 하나로
-- 정리한다. 값 검증은 하지 않는다(A안: 지갑의 주인은 클라이언트).
-- ---------------------------------------------------------------------------
create table if not exists public.saves (
	user_id    uuid primary key references auth.users(id) on delete cascade,
	data       jsonb not null,
	rev        int not null default 0,
	updated_at timestamptz not null default now()
);

create or replace function public.saves_guard() returns trigger
language plpgsql as $$
begin
	new.user_id := auth.uid();
	new.updated_at := now();
	if pg_column_size(new.data) > 262144 then
		raise exception 'save too large';
	end if;
	-- 오래된 판이 최신본을 덮어쓰지 못하게 (기기 두 대를 오갈 때).
	if tg_op = 'UPDATE' and new.rev <= old.rev then
		return old;
	end if;
	return new;
end $$;

drop trigger if exists saves_guard on public.saves;
create trigger saves_guard before insert or update on public.saves
	for each row execute function public.saves_guard();

alter table public.saves enable row level security;

drop policy if exists saves_own on public.saves;
create policy saves_own on public.saves
	for all to authenticated
	using (user_id = auth.uid()) with check (user_id = auth.uid());


-- ---------------------------------------------------------------------------
-- 주간 시상 — 정산은 아래 cron 이 하고, 클라이언트는 claim_rewards() 로 받기만
-- 한다. rewards 에 쓰기 정책이 없으므로 상금 행은 정산 함수만 만들 수 있다.
-- 금액은 클라이언트의 Ranks.WEEKLY_REWARDS = [500, 300, 200] 과 같아야 하고,
-- 통조림 캔은 Ranks.WEEKLY_CANS (1위 10캔 ~ 100위 1캔) 과 같아야 한다.
-- ---------------------------------------------------------------------------
create table if not exists public.rewards (
	user_id    uuid not null references auth.users(id) on delete cascade,
	week_id    int not null,
	mode       text not null,
	rank       int not null,
	gold       int not null,
	cans       int not null default 0,
	claimed_at timestamptz,
	primary key (user_id, week_id, mode)
);

-- 캔 이전에 만들어 둔 테이블에도 열을 붙인다 (이미 있으면 무시).
alter table public.rewards add column if not exists cans int not null default 0;

alter table public.rewards enable row level security;

drop policy if exists rewards_read on public.rewards;
create policy rewards_read on public.rewards
	for select to authenticated using (user_id = auth.uid());

-- 이 순위의 주간 캔 보상 (1위 10캔 ~ 100위 1캔, 그 밖은 0).
-- 클라이언트의 Ranks.WEEKLY_CANS 와 같은 값이어야 한다.
create or replace function public.week_cans(rnk int)
returns int language sql immutable as $$
	select case
		when rnk <= 1 then 10 when rnk <= 3 then 8 when rnk <= 5 then 7
		when rnk <= 10 then 6 when rnk <= 20 then 5 when rnk <= 30 then 4
		when rnk <= 50 then 3 when rnk <= 75 then 2 when rnk <= 100 then 1
		else 0 end;
$$;

-- 끝난 주의 보드에서 모드별 상위 100을 뽑아 상금 행을 만든다 (골드는 3위까지,
-- 캔은 100위까지). 같은 주를 두 번 정산해도 on conflict 로 한 번만 들어간다.
create or replace function public.settle_week(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	insert into public.rewards (user_id, week_id, mode, rank, gold, cans)
	select user_id, w, mode, rnk,
		coalesce((array[500, 300, 200])[rnk], 0), public.week_cans(rnk::int)
	from (
		select user_id, mode,
			row_number() over (
				partition by mode order by value desc, updated_at asc) as rnk
		from public.scores where week_id = w
	) t
	where rnk <= 100
	on conflict (user_id, week_id, mode) do nothing;
	get diagnostics n = row_count;
	return n;
end $$;

-- 미청구 상금을 모두 받아 합계를 돌려준다. 순위 판정은 이미 끝나 있으므로
-- 클라이언트가 할 수 있는 일은 "받기"뿐이다. 대전 랭킹 행(mode = 'battle')은 냥이 카드가
-- 주마다 달라 claim_battle_rewards() 로 따로 받는다 (아래 "대전 주간 최종 랭킹" 절).
create or replace function public.claim_rewards()
returns json language plpgsql security definer set search_path = public as $$
declare out json;
begin
	with c as (
		update public.rewards set claimed_at = now()
		where user_id = auth.uid() and claimed_at is null and mode <> 'battle'
		returning gold, cans
	)
	select json_build_object(
			'gold', coalesce(sum(gold), 0), 'cans', coalesce(sum(cans), 0))
		into out from c;
	return out;
end $$;

revoke execute on function public.settle_week(int) from public, anon, authenticated;
revoke execute on function public.week_cans(int) from public, anon;
grant execute on function public.claim_rewards() to authenticated;

-- 계정 삭제 (설정 > 계정 > 계정 삭제 — App Store 5.1.1(v)). 내 auth 행을 지우면
-- scores · saves · rewards 는 on delete cascade 로 같이 지워진다.
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public as $$
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;


-- ---------------------------------------------------------------------------
-- 주간 cron — 주 flip 은 월요일 00:00 KST = 일요일 15:00 UTC.
-- 정산은 그 직후(15:05 UTC)에 돌아 방금 끝난 주를 집계한다.
-- ---------------------------------------------------------------------------
select cron.unschedule('cattris-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-weekly-settle');
select cron.schedule('cattris-weekly-settle', '5 15 * * 0',
	$$ select public.settle_week(public.week_id() - 1) $$);

-- 오래된 주간 행은 치운다 (시즌 보드 = 음수 week_id 는 건드리지 않는다 — 지난 시즌도 보관).
select cron.unschedule('cattris-weekly-prune')
	where exists (select 1 from cron.job where jobname = 'cattris-weekly-prune');
select cron.schedule('cattris-weekly-prune', '20 15 * * 0',
	$$ delete from public.scores
	   where week_id >= 0 and week_id < public.week_id() - 8 $$);


-- ---------------------------------------------------------------------------
-- 4인 대전 트로피 (2026-12-05 초안 — docs/systems/battle.md 7절)
-- 트로피 점수는 클라이언트가 직접 쓸 수 없다: 표에는 읽기 정책만 있고, 값은
-- submit_match_result() (security definer) 만 바꾼다 — scores_guard 와 같은 생각.
-- 증감 계산은 mobile/battle/battle_rules.gd 의 trophy_delta() 와 같은 식이어야 한다:
--   기본 [+30, +10, -10, -25] + 보정 clamp((상대 평균 - 내 점수) / 25, ±10)
--   × (사람 1 + AI 0.5 의 합 / 상대 수), 브론즈(1200 미만)는 잃을 때만 절반, 0 아래로 안 내려감.
-- battle_matches 행은 매칭 함수(아래 battle_queue_poll)가 만들고, 그 판의 참가자만 결과를 한 번 낸다.
-- 결과에는 내 순위와 함께 "내가 본 사람들의 순위 표"(votes)를 싣는다. 트로피는 한 사람의 순위를
-- 그 판 사람의 과반이 같게 적었을 때만 바뀐다(battle_settle). 혼자 거짓 순위를 내도 반영되지 않는다.
-- ---------------------------------------------------------------------------
create table if not exists public.battle_trophies (
	user_id    uuid primary key references auth.users(id) on delete cascade,
	trophy     int not null default 1000 check (trophy >= 0),
	best       int not null default 1000,
	games      int not null default 0,
	wins       int not null default 0,
	name       text not null default '',
	cat        text not null default '',
	updated_at timestamptz not null default now()
);

create index if not exists battle_trophies_rank_idx
	on public.battle_trophies (trophy desc, updated_at);

alter table public.battle_trophies enable row level security;

drop policy if exists battle_trophies_read on public.battle_trophies;
create policy battle_trophies_read on public.battle_trophies
	for select to authenticated using (true);
-- insert / update / delete 정책 없음 = 클라이언트는 못 쓴다 (함수만 쓴다).

-- 한 판. players = 사람 참가자 user_id (AI 자리는 빼고), ai_trophies = AI 자리 트로피.
create table if not exists public.battle_matches (
	id          uuid primary key default gen_random_uuid(),
	seed        int  not null,
	players     uuid[] not null,
	ai_trophies int[] not null default '{}',
	created_at  timestamptz not null default now()
);

alter table public.battle_matches enable row level security;

drop policy if exists battle_matches_read on public.battle_matches;
create policy battle_matches_read on public.battle_matches
	for select to authenticated using (auth.uid() = any(players));

-- 결과 신고: 사람마다 한 줄. votes = {user_id: 순위} — 그 사람이 본 같은 판 사람들의 순위.
create table if not exists public.battle_results (
	match_id   uuid not null references public.battle_matches(id) on delete cascade,
	user_id    uuid not null references auth.users(id) on delete cascade,
	rank       int  not null check (rank between 1 and 4),
	floors     int  not null check (floors between 0 and 5000),
	votes      jsonb not null default '{}',
	created_at timestamptz not null default now(),
	primary key (match_id, user_id)
);

alter table public.battle_results enable row level security;

drop policy if exists battle_results_read on public.battle_results;
create policy battle_results_read on public.battle_results
	for select to authenticated using (user_id = auth.uid());

-- 정해진 결과: 과반이 같은 순위를 적어 트로피를 바꾼 사람. 한 판 한 사람 한 번.
create table if not exists public.battle_settled (
	match_id   uuid not null references public.battle_matches(id) on delete cascade,
	user_id    uuid not null references auth.users(id) on delete cascade,
	rank       int  not null,
	delta      int  not null,
	trophy     int  not null,
	created_at timestamptz not null default now(),
	primary key (match_id, user_id)
);

alter table public.battle_settled enable row level security;

drop policy if exists battle_settled_read on public.battle_settled;
create policy battle_settled_read on public.battle_settled
	for select to authenticated using (user_id = auth.uid());

-- 트로피 증감 — battle_rules.gd trophy_delta() 와 같은 식.
create or replace function public.battle_delta(mine int, p_rank int, opp int[], opp_ai boolean[])
returns int language plpgsql immutable as $$
declare
	base  int := (array[30, 10, -10, -25])[greatest(1, least(4, p_rank))];
	n     int := coalesce(array_length(opp, 1), 0);
	total numeric := 0;
	share numeric := 0;
	adj   numeric;
	d     numeric;
begin
	if n = 0 then
		return 0;
	end if;
	for i in 1 .. n loop
		total := total + opp[i];
		share := share + case when opp_ai[i] then 0.5 else 1.0 end;
	end loop;
	adj := greatest(-10, least(10, (total / n - mine) / 25.0));
	d := (base + adj) * share / n;
	if d < 0 and mine < 1200 then
		d := d / 2.0;
	end if;
	-- round half away from zero (GDScript round() 과 같다)
	return greatest(round(d)::int, -mine);
end $$;

-- 판 결과 정하기 (내부용 — 클라이언트가 직접 못 부른다). 아직 안 정해진 사람마다 신고(votes)를 센다:
--   ① 한 순위를 그 판 사람 수의 과반이 적었다 → 정한다
--   ② 사람이 다 냈거나 첫 신고 뒤 3분이 지났다 → 낸 사람 중 과반이 적은 순위로 정한다
--   (끊겨 못 낸 사람이 있어도 남은 사람들끼리 정해진다. 과반이 없으면 그 사람은 트로피가 그대로다.)
-- 증감은 판을 만들 때의 트로피로 battle_delta 를 계산해 지금 트로피에 더한다. 같은 판을 동시에 정하지 않게 잠근다.
create or replace function public.battle_settle(p_match uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
	m      public.battle_matches;
	n      int;
	subs   int;
	first  timestamptz;
	late   boolean;
	u      uuid;
	p      uuid;
	best_r int;
	best_c int;
	mine   int;
	cur    int;
	opp    int[];
	ai     boolean[];
	d      int;
	t      int;
begin
	perform pg_advisory_xact_lock(hashtext('cattris_battle_settle_' || p_match::text));
	select * into m from public.battle_matches where id = p_match;
	if not found then
		return;
	end if;
	n := coalesce(array_length(m.players, 1), 0);
	select count(*), min(r.created_at) into subs, first from public.battle_results r where r.match_id = p_match;
	if subs = 0 then
		return;
	end if;
	late := subs >= n or now() - first > interval '3 minutes';
	foreach u in array m.players loop
		continue when exists (select 1 from public.battle_settled s where s.match_id = p_match and s.user_id = u);
		select v.rk, v.cnt into best_r, best_c from (
			select (r.votes ->> u::text)::int as rk, count(*) as cnt
			from public.battle_results r
			where r.match_id = p_match and (r.votes ->> u::text) ~ '^[1-4]$'
			group by 1 order by 2 desc, 1 desc limit 1) v;
		continue when best_r is null;
		continue when not (best_c * 2 > n or (late and best_c * 2 > subs));
		insert into public.battle_trophies (user_id) values (u) on conflict (user_id) do nothing;
		select bt.trophy into cur from public.battle_trophies bt where bt.user_id = u for update;
		-- 증감은 판을 만들 때의 트로피(m.trophies)로 계산한다 — 앱이 판 정보로 계산한 값과 같게.
		mine := coalesce(m.trophies[array_position(m.players, u)], cur);
		opp := '{}';
		ai := '{}';
		foreach p in array m.players loop
			if p <> u then
				t := coalesce(m.trophies[array_position(m.players, p)],
					(select bt.trophy from public.battle_trophies bt where bt.user_id = p), 1000);
				opp := opp || t;
				ai := ai || false;
			end if;
		end loop;
		foreach t in array m.ai_trophies loop
			opp := opp || t;
			ai := ai || true;
		end loop;
		d := public.battle_delta(mine, best_r, opp, ai);
		update public.battle_trophies bt set
			trophy = greatest(0, bt.trophy + d),
			best = greatest(bt.best, bt.trophy + d),
			games = bt.games + 1,
			wins = bt.wins + case when best_r = 1 then 1 else 0 end,
			updated_at = now()
		where bt.user_id = u;
		insert into public.battle_settled (match_id, user_id, rank, delta, trophy)
			values (p_match, u, best_r, d, greatest(0, cur + d));
	end loop;
end $$;

-- 내 결과 (정해졌으면 settled = true 와 그때의 트로피·증감, 아니면 지금 트로피·증감 0)
create or replace function public.battle_my_result(p_match uuid)
returns table (trophy int, delta int, settled boolean, rank int)
language plpgsql security definer set search_path = public as $$
begin
	if exists (select 1 from public.battle_settled s where s.match_id = p_match and s.user_id = auth.uid()) then
		return query select s.trophy, s.delta, true, s.rank from public.battle_settled s
			where s.match_id = p_match and s.user_id = auth.uid();
	else
		return query select coalesce((select bt.trophy from public.battle_trophies bt
			where bt.user_id = auth.uid()), 1000), 0, false, 0;
	end if;
end $$;

-- 결과 내기: 그 판의 참가자만, 한 번만, 30분 안에. p_votes = {user_id: 순위} (내가 본 사람들의 순위,
-- 그 판 사람만 · 1~4 만 남기고 내 칸은 p_rank 로 덮는다). 내고 나서 판 결과를 정해 본다.
drop function if exists public.submit_match_result(uuid, int, int);
create or replace function public.submit_match_result(p_match uuid, p_rank int, p_floors int,
	p_votes jsonb default '{}')
returns table (trophy int, delta int, settled boolean, rank int)
language plpgsql security definer set search_path = public as $$
declare
	me    uuid := auth.uid();
	m     public.battle_matches;
	v     jsonb := '{}';
	p     uuid;
begin
	if me is null then
		raise exception 'not signed in';
	end if;
	select * into m from public.battle_matches bm where bm.id = p_match;
	if not found or not (me = any(m.players)) then
		raise exception 'not in this match';
	end if;
	if now() - m.created_at > interval '30 minutes' then
		raise exception 'match expired';
	end if;
	if p_rank not between 1 and 4 then
		raise exception 'bad rank';
	end if;
	if exists (select 1 from public.battle_results r where r.match_id = p_match and r.user_id = me) then
		raise exception 'already submitted';
	end if;
	foreach p in array m.players loop
		if p = me then
			v := v || jsonb_build_object(p::text, p_rank);
		elsif coalesce(p_votes ->> p::text, '') ~ '^[1-4]$' then
			v := v || jsonb_build_object(p::text, (p_votes ->> p::text)::int);
		end if;
	end loop;
	insert into public.battle_results (match_id, user_id, rank, floors, votes)
		values (p_match, me, p_rank, greatest(0, least(5000, p_floors)), v);
	perform public.battle_settle(p_match);
	return query select * from public.battle_my_result(p_match);
end $$;

-- 결과가 정해졌는지 다시 보기 (기다린 시간이 지나 정할 것이 있으면 정한다). 그 판 사람만.
create or replace function public.battle_result_poll(p_match uuid)
returns table (trophy int, delta int, settled boolean, rank int)
language plpgsql security definer set search_path = public as $$
begin
	if not exists (select 1 from public.battle_matches bm where bm.id = p_match and auth.uid() = any(bm.players)) then
		raise exception 'not in this match';
	end if;
	perform public.battle_settle(p_match);
	return query select * from public.battle_my_result(p_match);
end $$;

revoke execute on function public.battle_settle(uuid) from public, anon, authenticated;
revoke execute on function public.battle_my_result(uuid) from public, anon;
grant execute on function public.battle_my_result(uuid) to authenticated;
revoke execute on function public.submit_match_result(uuid, int, int, jsonb) from public, anon;
grant execute on function public.submit_match_result(uuid, int, int, jsonb) to authenticated;
revoke execute on function public.battle_result_poll(uuid) from public, anon;
grant execute on function public.battle_result_poll(uuid) to authenticated;


-- ---------------------------------------------------------------------------
-- 4인 대전 실매칭 + WebRTC 연결 중개 (2026-12-05 초안 — docs/systems/battle.md 8절)
-- 게임 데이터는 P2P(WebRTC)로 오가고, 서버는 ① 매칭 대기열 ② 연결 정보(SDP·ICE) 전달
-- ③ 트로피(위 절)만 맡는다. 클라이언트: mobile/battle/battle_server.gd.
-- 표는 전부 정책이 없어 클라이언트가 직접 읽고 쓰지 못한다 — 아래 함수(security definer)로만.
-- 매칭은 cron 없이 대기 중인 클라이언트의 battle_queue_poll() 호출이 돌린다(1초마다).
-- 범위: 기다린 시간 0~5초 ±100, 5~10초 ±200, 그 뒤 ±400. 20초가 지나도 네 명이 안 차면
-- 잡힌 사람(혼자여도)만으로 판을 만들고 빈자리는 AI(트로피는 사람 평균 ±120).
-- battle_rules.gd 의 MATCH_RANGE / MATCH_STEP / MATCH_AI_AFTER 와 같은 값이어야 한다.
-- ---------------------------------------------------------------------------
create table if not exists public.battle_queue (
	user_id   uuid primary key references auth.users(id) on delete cascade,
	trophy    int  not null,
	name      text not null default '',
	cat       text not null default '',
	joined_at timestamptz not null default now(),
	match_id  uuid references public.battle_matches(id) on delete set null,
	seat      int
);

alter table public.battle_queue enable row level security;

alter table public.battle_matches add column if not exists names text[] not null default '{}';
alter table public.battle_matches add column if not exists cats text[] not null default '{}';
alter table public.battle_matches add column if not exists trophies int[] not null default '{}';

create table if not exists public.battle_signals (
	id        bigserial primary key,
	match_id  uuid not null references public.battle_matches(id) on delete cascade,
	from_seat int  not null,
	to_seat   int  not null,
	kind      text not null,
	payload   text not null,
	created_at timestamptz not null default now()
);

create index if not exists battle_signals_to_idx on public.battle_signals (match_id, to_seat, id);
alter table public.battle_signals enable row level security;

-- 내 트로피 (없으면 1000 으로 만든다)
create or replace function public.battle_my_trophy()
returns table (trophy int, best int, games int, wins int)
language plpgsql security definer set search_path = public as $$
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	insert into public.battle_trophies (user_id) values (auth.uid()) on conflict (user_id) do nothing;
	return query select bt.trophy, bt.best, bt.games, bt.wins
		from public.battle_trophies bt where bt.user_id = auth.uid();
end $$;

-- 판 정보 (JSON): 내 자리 · 씨앗 · 사람들 · AI 트로피
create or replace function public.battle_match_info(m public.battle_matches, me uuid)
returns jsonb language sql stable as $$
	select jsonb_build_object(
		'match', m.id, 'seed', m.seed,
		'seat', array_position(m.players, me) - 1,
		'ids', to_jsonb(m.players), 'names', to_jsonb(m.names), 'cats', to_jsonb(m.cats),
		'trophies', to_jsonb(m.trophies), 'ai', to_jsonb(m.ai_trophies));
$$;

-- 대기열에 들어간다 (이미 있으면 새로 줄 선다)
create or replace function public.battle_queue_join(p_name text, p_cat text)
returns void language plpgsql security definer set search_path = public as $$
declare t int;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	insert into public.battle_trophies (user_id) values (auth.uid()) on conflict (user_id) do nothing;
	select bt.trophy into t from public.battle_trophies bt where bt.user_id = auth.uid();
	insert into public.battle_queue (user_id, trophy, name, cat)
		values (auth.uid(), t, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set trophy = excluded.trophy, name = excluded.name,
		cat = excluded.cat, joined_at = now(), match_id = null, seat = null;
end $$;

create or replace function public.battle_queue_leave()
returns void language sql security definer set search_path = public as $$
	delete from public.battle_queue where user_id = auth.uid() and match_id is null;
$$;

-- 판이 잡혔으면 판 정보, 아직이면 {"waiting": 기다린 초, "near": 범위 안 사람 수}
create or replace function public.battle_queue_poll()
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	me    public.battle_queue;
	m     public.battle_matches;
	wait  numeric;
	rng   int;
	grp   uuid[];
	ids   uuid[];
	nms   text[];
	cts   text[];
	trs   int[];
	ai    int[] := '{}';
	avg_t int;
	r     record;
	u     uuid;
	i     int := 0;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_battle_queue'));
	-- 오래 멈춘 줄은 치운다 (앱을 꺼 버린 사람)
	delete from public.battle_queue q
		where (q.match_id is null and q.joined_at < now() - interval '90 seconds')
		   or q.joined_at < now() - interval '15 minutes';
	select * into me from public.battle_queue q where q.user_id = auth.uid();
	if not found then
		return jsonb_build_object('gone', true);
	end if;
	if me.match_id is not null then
		select * into m from public.battle_matches bm where bm.id = me.match_id;
		return public.battle_match_info(m, auth.uid());
	end if;
	wait := extract(epoch from now() - me.joined_at);
	rng := case when wait < 5 then 100 when wait < 10 then 200 else 400 end;
	select array_agg(q.user_id order by q.joined_at) into grp from (
		select q.user_id, q.joined_at from public.battle_queue q
		where q.match_id is null and abs(q.trophy - me.trophy) <= rng
		order by (q.user_id = auth.uid()) desc, q.joined_at
		limit 4) q;
	if coalesce(array_length(grp, 1), 0) < 4 and wait < 20 then
		return jsonb_build_object('waiting', round(wait), 'near', coalesce(array_length(grp, 1), 0));
	end if;
	-- 판 만들기: 사람은 줄 선 순서대로 자리 0, 1, … , 빈자리는 AI
	ids := '{}'; nms := '{}'; cts := '{}'; trs := '{}';
	for r in select q.* from public.battle_queue q where q.user_id = any(grp) order by q.joined_at loop
		ids := ids || r.user_id;
		nms := nms || r.name;
		cts := cts || r.cat;
		trs := trs || r.trophy;
	end loop;
	select round(avg(x))::int into avg_t from unnest(trs) x;
	for k in 1 .. 4 - array_length(ids, 1) loop
		ai := ai || greatest(0, avg_t + (floor(random() * 241) - 120)::int);
	end loop;
	insert into public.battle_matches (seed, players, ai_trophies, names, cats, trophies)
		values ((floor(random() * 1073741823) + 1)::int, ids, ai, nms, cts, trs)
		returning * into m;
	foreach u in array ids loop
		update public.battle_queue q set match_id = m.id, seat = i where q.user_id = u;
		i := i + 1;
	end loop;
	return public.battle_match_info(m, auth.uid());
end $$;

-- 연결 정보 보내기·받기 (SDP 제안·답, ICE 후보). 그 판 사람만.
create or replace function public.battle_signal_send(p_match uuid, p_to int, p_kind text, p_payload text)
returns void language plpgsql security definer set search_path = public as $$
declare
	m    public.battle_matches;
	seat int;
begin
	select * into m from public.battle_matches bm where bm.id = p_match;
	seat := array_position(m.players, auth.uid()) - 1;
	if seat is null then
		raise exception 'not in this match';
	end if;
	if length(p_payload) > 20000 or p_kind not in ('offer', 'answer', 'ice', 'bye') then
		raise exception 'bad signal';
	end if;
	insert into public.battle_signals (match_id, from_seat, to_seat, kind, payload)
		values (p_match, seat, p_to, p_kind, p_payload);
	delete from public.battle_signals s where s.created_at < now() - interval '10 minutes';
end $$;

create or replace function public.battle_signal_poll(p_match uuid, p_after bigint)
returns table (id bigint, from_seat int, kind text, payload text)
language plpgsql security definer set search_path = public as $$
declare
	m    public.battle_matches;
	seat int;
begin
	select * into m from public.battle_matches bm where bm.id = p_match;
	seat := array_position(m.players, auth.uid()) - 1;
	if seat is null then
		raise exception 'not in this match';
	end if;
	return query select s.id, s.from_seat, s.kind, s.payload from public.battle_signals s
		where s.match_id = p_match and s.to_seat = seat and s.id > p_after order by s.id;
end $$;

do $$
declare f text;
begin
	foreach f in array array[
		'battle_my_trophy()', 'battle_queue_join(text, text)', 'battle_queue_leave()',
		'battle_queue_poll()', 'battle_signal_send(uuid, int, text, text)',
		'battle_signal_poll(uuid, bigint)', 'battle_match_info(public.battle_matches, uuid)'] loop
		execute format('revoke execute on function public.%s from public, anon', f);
		execute format('grant execute on function public.%s to authenticated', f);
	end loop;
end $$;


-- ---------------------------------------------------------------------------
-- 4인 대전 주간 최종 랭킹 보상 (2026-12-07 원더 "최종랭킹 1위~50위 까지는 조금더 큰보상",
-- docs/systems/battle.md 10.4절)
-- 주가 끝나면 cron 이 그 주에 서버 판(과반 결과가 난 판 = battle_settled)을 5판 이상 친 사람을
-- 그 주 마지막 판 뒤 트로피 순으로 줄 세워 50위까지 rewards 행(mode = 'battle')을 만든다.
-- 트로피는 서버 판으로만 바뀌므로 "그 주 마지막 판 뒤 트로피" = 그 주 끝 트로피다.
-- 값은 mobile/battle/battle_reward.gd 의 RANK_PRIZES · RANK_TOP · RANK_MIN_GAMES 와 같아야 한다.
-- 카드는 그 주 대전 냥이(클라이언트가 주 번호로 고른다), 캔은 지갑으로.
-- ---------------------------------------------------------------------------
alter table public.rewards add column if not exists cards int not null default 0;

-- 순위 → {카드, 캔}. 50위 밖은 {0, 0}.
create or replace function public.battle_rank_prize(rnk int)
returns int[] language sql immutable as $$
	select case
		when rnk < 1 then array[0, 0]
		when rnk <= 1 then array[50, 20]
		when rnk <= 3 then array[40, 15]
		when rnk <= 10 then array[30, 10]
		when rnk <= 30 then array[20, 6]
		when rnk <= 50 then array[15, 3]
		else array[0, 0] end;
$$;

-- 주 w 를 정산한다. 같은 주를 두 번 돌려도 on conflict 로 한 번만 들어간다. 만든 행 수를 돌려준다.
create or replace function public.battle_settle_week(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	insert into public.rewards (user_id, week_id, mode, rank, gold, cans, cards)
	select user_id, w, 'battle', rnk, 0,
		(public.battle_rank_prize(rnk::int))[2], (public.battle_rank_prize(rnk::int))[1]
	from (
		select user_id, row_number() over (order by trophy desc, last_at asc) as rnk
		from (
			select distinct on (s.user_id) s.user_id, s.trophy, s.created_at as last_at,
				count(*) over (partition by s.user_id) as games
			from public.battle_settled s
			where public.week_id(s.created_at) = w
			order by s.user_id, s.created_at desc
		) last_game
		where games >= 5
	) t
	where rnk <= 50
	on conflict (user_id, week_id, mode) do nothing;
	get diagnostics n = row_count;
	return n;
end $$;

-- 내 미청구 대전 랭킹 보상을 받는다 — [{week, rank, cards, cans}, ...] (없으면 []).
create or replace function public.claim_battle_rewards()
returns json language plpgsql security definer set search_path = public as $$
declare out json;
begin
	with c as (
		update public.rewards set claimed_at = now()
		where user_id = auth.uid() and claimed_at is null and mode = 'battle'
		returning week_id, rank, cards, cans
	)
	select coalesce(json_agg(json_build_object(
			'week', week_id, 'rank', rank, 'cards', cards, 'cans', cans) order by week_id), '[]'::json)
		into out from c;
	return out;
end $$;

revoke execute on function public.battle_settle_week(int) from public, anon, authenticated;
revoke execute on function public.battle_rank_prize(int) from public, anon;
grant execute on function public.claim_battle_rewards() to authenticated;

-- 주 flip(일요일 15:00 UTC = 월요일 00:00 KST) 직후, 혼자 판 정산(15:05) 다음에 돈다.
select cron.unschedule('cattris-battle-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-battle-weekly-settle');
select cron.schedule('cattris-battle-weekly-settle', '6 15 * * 0',
	$$ select public.battle_settle_week(public.week_id() - 1) $$);
