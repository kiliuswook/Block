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
-- 리더보드 — 보드 하나 = (mode, week_id) 한 쌍. week_id = -1 이 누적 보드고
-- 주간 보드는 그 주차 번호를 쓴다. 지난 주 보드는 밀어 옮기지 않고 그대로
-- 남으므로 롤오버 코드가 아예 없다.
-- ---------------------------------------------------------------------------
create table if not exists public.scores (
	user_id    uuid not null references auth.users(id) on delete cascade,
	mode       text not null check (mode in ('endless', 'classic', 'single')),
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

-- 제출 검증. A안이라 정밀한 치팅 판정은 하지 않고, 남의 행으로 위장하는 것과
-- 눈에 띄게 말이 안 되는 값·오래된 주차만 막는다. keep-best 도 여기서 지킨다.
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

drop trigger if exists scores_guard on public.scores;
create trigger scores_guard before insert or update on public.scores
	for each row execute function public.scores_guard();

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
		where user_id = auth.uid() and claimed_at is null and mode not in ('battle', 'coop')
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

-- 오래된 주간 행은 치운다 (누적 보드 week_id = -1 은 건드리지 않는다).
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
--   × (사람 1 + AI 0.5 의 합 / 상대 수), 평민(1200 미만)은 잃을 때만 절반, 0 아래로 안 내려감.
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
-- 범위: 기다린 시간 0~5초 ±100, 5~10초 ±200, 그 뒤 ±400. 10초가 지나도(2026-12-09 원더, 예전 20초) 네 명이 안 차면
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
	-- 순위판에 보일 이름·냥이 (2026-12-08 대전 순위 보기 — 아래 "대전 순위 보기" 절)
	update public.battle_trophies set name = left(coalesce(p_name, ''), 24),
		cat = left(coalesce(p_cat, ''), 32) where user_id = auth.uid();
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
	if coalesce(array_length(grp, 1), 0) < 4 and wait < 10 then  -- 2026-12-09: 20 → 10초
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
		when rnk <= 1 then array[0, 20]
		when rnk <= 3 then array[0, 15]
		when rnk <= 10 then array[0, 10]
		when rnk <= 30 then array[0, 6]
		when rnk <= 50 then array[0, 3]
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
-- (2026-12-14부터 같은 cron 이 정산 뒤 트로피 한 등급 내리기도 돈다 — 맨 끝 "한 등급 내리기" 절이 이 예약을 다시 건다.)
select cron.unschedule('cattris-battle-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-battle-weekly-settle');
select cron.schedule('cattris-battle-weekly-settle', '6 15 * * 0',
	$$ select public.battle_settle_week(public.week_id() - 1) $$);


-- ---------------------------------------------------------------------------
-- 대전 순위 보기 (2026-12-08, docs/systems/battle.md 11절)
-- 주간 최종 랭킹(battle_settle_week)과 같은 줄 세우기로 상위 p_top 명 + 내 위아래 p_near 명만 돌려준다.
-- 이름·냥이는 battle_trophies.name/cat (battle_queue_join 이 채운다). 운영 반영: ops/battle_rank_board.sql
-- ---------------------------------------------------------------------------
-- 주별로 빨리 찾게.
create index if not exists battle_settled_time_idx on public.battle_settled (created_at);

-- 순위판. 돌려줌(JSON):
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


-- ---------------------------------------------------------------------------
-- 프로필 · 업적 트로피 · 주간 랭킹 역대 기록 (2026-12-08, docs/systems/profile.md)
-- 운영 서버 반영은 ops/profile_trophies.sql (지난 주 기록 채우기까지 한다).
-- ---------------------------------------------------------------------------

-- 1) 프로필 ---------------------------------------------------------------------
create table if not exists public.profiles (
	user_id    uuid primary key references auth.users(id) on delete cascade,
	name       text not null default '',
	cat        text not null default '',
	level      int  not null default 0,
	shown      text[] not null default '{}',
	trophies   text[] not null default '{}',
	updated_at timestamptz not null default now()
);

create or replace function public.profiles_guard() returns trigger
language plpgsql as $$
begin
	new.user_id := auth.uid();
	new.updated_at := now();
	new.name := left(coalesce(new.name, ''), 24);
	new.cat := left(coalesce(new.cat, ''), 32);
	new.level := greatest(0, least(coalesce(new.level, 0), 999));
	new.shown := coalesce(new.shown[1:3], '{}');
	new.trophies := coalesce(new.trophies[1:20], '{}');
	if exists (select 1 from unnest(new.shown || new.trophies) t where length(t) > 24) then
		raise exception 'bad trophy id';
	end if;
	return new;
end $$;

drop trigger if exists profiles_guard on public.profiles;
create trigger profiles_guard before insert or update on public.profiles
	for each row execute function public.profiles_guard();

alter table public.profiles enable row level security;

drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles
	for select to authenticated using (true);

drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
	for insert to authenticated with check (user_id = auth.uid());

drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles
	for update to authenticated
	using (user_id = auth.uid()) with check (user_id = auth.uid());

-- 2) 주간 랭킹 역대 기록 ------------------------------------------------------------
create table if not exists public.week_ranks (
	user_id  uuid not null references auth.users(id) on delete cascade,
	week_id  int  not null,
	mode     text not null,
	rank     int  not null,
	value    int  not null,
	players  int  not null,
	primary key (user_id, week_id, mode)
);

create index if not exists week_ranks_user_idx on public.week_ranks (user_id, week_id desc);

alter table public.week_ranks enable row level security;

-- 순위는 랭킹 화면에 어차피 공개된 값이라 모두 읽을 수 있다. 쓰기 정책은 없다(아래 함수만 쓴다).
drop policy if exists week_ranks_read on public.week_ranks;
create policy week_ranks_read on public.week_ranks
	for select to authenticated using (true);

-- 3) 한 주를 기록한다 — 순위 매기는 법은 settle_week 와 같다(값 높은 순, 같으면 먼저 낸 사람).
create or replace function public.record_week_ranks(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	insert into public.week_ranks (user_id, week_id, mode, rank, value, players)
	select user_id, w, mode, rnk::int, value, cnt::int
	from (
		select user_id, mode, value,
			row_number() over (partition by mode order by value desc, updated_at asc) as rnk,
			count(*) over (partition by mode) as cnt
		from public.scores where week_id = w and value > 0
	) t
	on conflict (user_id, week_id, mode) do nothing;
	get diagnostics n = row_count;
	return n;
end $$;

revoke execute on function public.record_week_ranks(int) from public, anon, authenticated;

-- 매주 월요일 00:05 KST 정산(15:05 UTC) 다음, 오래된 행 치우기(15:20) 전에 돈다.
select cron.unschedule('cattris-weekly-history')
	where exists (select 1 from cron.job where jobname = 'cattris-weekly-history');
select cron.schedule('cattris-weekly-history', '10 15 * * 0',
	$$ select public.record_week_ranks(public.week_id() - 1) $$);


-- 5) 프로필 읽기 — 프로필 행이 아직 없는 사람(예전 앱)은 랭킹 행의 이름·냥이로 채운다.
create or replace function public.get_profile(p_user uuid)
returns json language sql stable security definer set search_path = public as $$
	select json_build_object(
		'id', p_user,
		'name', coalesce(p.name, s.name, ''),
		'cat', coalesce(p.cat, s.cat, ''),
		'level', coalesce(p.level, 0),
		'shown', coalesce(to_json(p.shown), '[]'::json),
		'trophies', coalesce(to_json(p.trophies), '[]'::json),
		'weeks', coalesce((
			select json_agg(json_build_object('week', w.week_id, 'mode', w.mode, 'rank', w.rank,
					'value', w.value, 'players', w.players) order by w.week_id desc, w.mode)
			from (select * from public.week_ranks where user_id = p_user
				order by week_id desc, mode limit 40) w), '[]'::json))
	from (select 1) one
	left join public.profiles p on p.user_id = p_user
	left join lateral (select name, cat from public.scores where user_id = p_user
		order by updated_at desc limit 1) s on true;
$$;

revoke execute on function public.get_profile(uuid) from public, anon;
grant execute on function public.get_profile(uuid) to authenticated;


-- ===========================================================================
-- 협동 랭킹 · 트로피 · 주간 보상 (2026-12-09) — 운영 반영: ops/coop_rank.sql
-- ⚠ 같은 날 맨 아래 "멀티 순위" 절(ops/multi_rank.sql)이 협동 따로 순위·보상을 걷고 coop_submit 을 바꿨다.
-- ===========================================================================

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


-- ===========================================================================
-- 멀티 순위 하나로 · 협동 트로피 오르내림 (2026-12-09) — 운영 반영: ops/multi_rank.sql
-- ===========================================================================

-- 멀티 순위 하나로 · 협동 트로피 오르내림 (2026-12-09, 원더: "협동모드 순위 개념을 개선해줘. 4인이 함께하는데
-- 최고층수로만 하면 4인 모두가 동일 등수가 돼. 협동모드에서도 트로피 점수 개념으로 … 대전/협동을 하나의
-- 순위(트로피점수)를 함께 표현"). docs/systems/coop.md 8절 · battle.md 11절. ops/coop_rank.sql 을 대신한다.
-- 값은 Claude 제안(원더 확인 전) — mobile/coop/coop_rules.gd 의 TROPHY_* 와 같아야 한다:
--   · 협동 한 판 트로피 = 팀 몫 + 팀 안 내 순위 몫.
--       팀 몫 = clamp(round((팀 층수 − 목표 층수) / 3), −10, +10), 목표 층수 = 30 + (내 트로피 − 1000) / 20 (1000 아래는 30).
--       팀 안 순위 = 판 동안 내 냥이가 가장 높이 오른 층 순(같으면 덜 쓰러진 쪽) → 1~4위 [+8, +3, −3, −8].
--       평민(1200 미만)은 잃을 때만 절반, 0 아래로 안 내려감. 앞 판과 45초 안이면 0(같은 판을 두 번 내지 못하게).
--   · 순위 하나 = 대전과 같은 battle_trophies.trophy. 이번 주 대전 판(battle_settled) + 협동 판(coop_trophy_log)을
--     합쳐 5판 이상 친 사람을 그 주 마지막 판 뒤 트로피 순으로(같으면 먼저 끝낸 사람).
--   · 주간 보상 하나 = 대전 주간 최종 랭킹 보상(battle_rank_prize · 카드 + 캔)을 이 순위로. 협동 따로 보상·순위는 없앤다
--     (coop_settle_week 예약·coop_rank_board·claim_coop_rewards·coop_rank_prize·coop_trophy).
-- ops/multi_rank.sql 과 같다. 몇 번 실행해도 같다.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run. 확인: 맨 아래 쿼리.

-- 1) 협동 판 트로피 기록 — 대전의 battle_settled 와 같은 몫(순위·주간 보상의 판 수·주 끝 트로피).
create table if not exists public.coop_trophy_log (
	id         bigserial primary key,
	user_id    uuid not null references auth.users(id) on delete cascade,
	floors     int  not null,
	place      int  not null,
	delta      int  not null,
	trophy     int  not null,
	created_at timestamptz not null default now()
);
create index if not exists coop_trophy_log_user_idx on public.coop_trophy_log (user_id, created_at desc);
create index if not exists coop_trophy_log_time_idx on public.coop_trophy_log (created_at);
alter table public.coop_trophy_log enable row level security;
drop policy if exists coop_trophy_log_read on public.coop_trophy_log;
create policy coop_trophy_log_read on public.coop_trophy_log
	for select to authenticated using (user_id = auth.uid());

-- 2) 협동 한 판 트로피 증감 — coop_rules.gd trophy_delta() 와 같은 식 (2026-12-09 원더 "순위별 트로피 보상":
--    판 순위(탈락 순서)로 대전과 같은 battle_delta 를 쓴다. 1단계 동료는 모두 AI 라 opp = 내 트로피 AI 셋.
--    f(층수)는 더 쓰지 않는다 — coop_submit 의 인자를 바꾸지 않으려고 남겨 둔다.)
create or replace function public.coop_delta(mine int, f int, p_place int)
returns int language sql immutable as $$
	select public.battle_delta(coalesce(mine, 1000), greatest(1, least(4, coalesce(p_place, 4))),
		array[coalesce(mine, 1000), coalesce(mine, 1000), coalesce(mine, 1000)], array[true, true, true]);
$$;

-- 3) 판 끝: 이번 주 협동 최고 층(기록용)을 남기고, 트로피를 올리거나 내린다.
--    돌려줌: {"trophy": 지금 트로피, "delta": 바뀐 만큼}.
drop function if exists public.coop_submit(int, text, text);
create or replace function public.coop_submit(p_floors int, p_place int, p_name text, p_cat text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	f     int := greatest(0, least(coalesce(p_floors, 0), 5000));
	pl    int := greatest(1, least(coalesce(p_place, 4), 4));
	me    uuid := auth.uid();
	cur   int;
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
	insert into public.battle_trophies (user_id, name, cat)
		values (me, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set name = excluded.name, cat = excluded.cat;
	select bt.trophy into cur from public.battle_trophies bt where bt.user_id = me for update;
	if not exists (select 1 from public.coop_trophy_log l
			where l.user_id = me and l.created_at > now() - interval '45 seconds') then
		d := public.coop_delta(cur, f, pl);
	end if;
	t := greatest(cur + d, 0);
	update public.battle_trophies set trophy = t, best = greatest(best, t),
		updated_at = case when d <> 0 then now() else updated_at end
		where user_id = me;
	insert into public.coop_trophy_log (user_id, floors, place, delta, trophy)
		values (me, f, pl, t - cur, t);
	return jsonb_build_object('trophy', t, 'delta', t - cur);
end $$;
revoke execute on function public.coop_submit(int, int, text, text) from public, anon;
grant execute on function public.coop_submit(int, int, text, text) to authenticated;

-- 4) 이번 주 멀티 판(대전 + 협동) — 사람마다 판 수 · 마지막 판 뒤 트로피 · 그 시각.
create or replace function public.multi_week_last(w int)
returns table (user_id uuid, trophy int, last_at timestamptz, games bigint, battle_games bigint, coop_games bigint)
language sql stable security definer set search_path = public as $$
	with g as (
		select s.user_id, s.trophy, s.created_at, 'b' as kind from public.battle_settled s
		where s.created_at >= to_timestamp(w::bigint * 604800 + 313200)
			and s.created_at < to_timestamp((w::bigint + 1) * 604800 + 313200)
		union all
		select l.user_id, l.trophy, l.created_at, 'c' from public.coop_trophy_log l
		where l.created_at >= to_timestamp(w::bigint * 604800 + 313200)
			and l.created_at < to_timestamp((w::bigint + 1) * 604800 + 313200)
	)
	select distinct on (g.user_id) g.user_id, g.trophy, g.created_at,
		count(*) over (partition by g.user_id),
		count(*) filter (where g.kind = 'b') over (partition by g.user_id),
		count(*) filter (where g.kind = 'c') over (partition by g.user_id)
	from g
	order by g.user_id, g.created_at desc;
$$;
revoke execute on function public.multi_week_last(int) from public, anon, authenticated;

-- 5) 순위판 (이름은 그대로 battle_rank_board — 앱이 부르는 곳이 같다). 대전 + 협동 5판 이상 · 트로피 순.
--   {"week","total","min_games":5,"me":{"rank","trophy","games","battle","coop"},
--    "rows":[{"rank","id","name","cat","trophy","games"}, ...]}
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
		select * from public.multi_week_last(w)
	), ranked as (
		select user_id, trophy, games, row_number() over (order by trophy desc, last_at asc) as rnk
		from last_game where games >= 5
	), mine as (
		select coalesce((select r.rnk from ranked r where r.user_id = me), 0) as rnk,
			coalesce((select l.games from last_game l where l.user_id = me), 0) as games,
			coalesce((select l.battle_games from last_game l where l.user_id = me), 0) as bg,
			coalesce((select l.coop_games from last_game l where l.user_id = me), 0) as cg
	)
	select jsonb_build_object(
		'week', w,
		'total', (select count(*) from ranked),
		'min_games', 5,
		'me', (select jsonb_build_object('rank', m.rnk,
				'trophy', coalesce((select bt.trophy from public.battle_trophies bt where bt.user_id = me), 1000),
				'games', m.games, 'battle', m.bg, 'coop', m.cg) from mine m),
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

-- 6) 주간 최종 랭킹 보상도 같은 줄 세우기로 (카드 + 캔, battle_rank_prize 그대로).
create or replace function public.battle_settle_week(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	insert into public.rewards (user_id, week_id, mode, rank, gold, cans, cards)
	select user_id, w, 'battle', rnk, 0,
		(public.battle_rank_prize(rnk::int))[2], (public.battle_rank_prize(rnk::int))[1]
	from (
		select user_id, row_number() over (order by trophy desc, last_at asc) as rnk
		from public.multi_week_last(w) where games >= 5
	) t
	where rnk <= 50
	on conflict (user_id, week_id, mode) do nothing;
	get diagnostics n = row_count;
	return n;
end $$;
revoke execute on function public.battle_settle_week(int) from public, anon, authenticated;

-- 7) 협동 따로 순위·보상을 걷는다 (행을 지우지 않는다 — coop_scores 는 협동 최고 기록으로 남긴다).
select cron.unschedule('cattris-coop-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-coop-weekly-settle');
drop function if exists public.coop_settle_week(int);
drop function if exists public.coop_rank_board(int, int);
drop function if exists public.claim_coop_rewards();
drop function if exists public.coop_rank_prize(int);
drop function if exists public.coop_trophy(int);

-- 확인
select (select string_agg(proname, ',' order by proname) from pg_proc
		where proname in ('coop_submit', 'coop_delta', 'multi_week_last', 'battle_rank_board', 'battle_settle_week',
			'coop_settle_week', 'coop_rank_board', 'claim_coop_rewards', 'coop_rank_prize', 'coop_trophy')) as fns,
	(select pg_get_function_identity_arguments(oid) from pg_proc where proname = 'coop_submit') as submit_args,
	(select count(*) from cron.job where jobname = 'cattris-coop-weekly-settle') as coop_cron,
	(select count(*) from cron.job where jobname = 'cattris-battle-weekly-settle') as battle_cron,
	public.coop_delta(1000, 0, 1) as d_1000_p1,
	public.coop_delta(1000, 0, 4) as d_1000_p4,
	public.coop_delta(1600, 0, 2) as d_1600_p2,
	(select count(*) from public.coop_trophy_log) as log_rows;


-- ---------------------------------------------------------------------------
-- 협동 실매칭 (2026-12-10) — ops/coop_match.sql 과 같다. docs/systems/coop.md 6절.
-- ---------------------------------------------------------------------------


alter table public.battle_matches add column if not exists kind text not null default 'battle';

create table if not exists public.coop_queue (
	user_id   uuid primary key references auth.users(id) on delete cascade,
	trophy    int  not null default 1000,
	name      text not null default '',
	cat       text not null default '',
	ver       int  not null default 0,
	joined_at timestamptz not null default now(),
	match_id  uuid references public.battle_matches(id) on delete set null,
	seat      int
);

alter table public.coop_queue enable row level security;  -- 정책 없음: 아래 함수로만

-- 줄 서기 (이미 있으면 새로 선다). p_ver = 앱의 협동 판 규칙 버전 — 같은 버전끼리만 잡는다.
create or replace function public.coop_queue_join(p_name text, p_cat text, p_ver int)
returns void language plpgsql security definer set search_path = public as $$
declare t int;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	select bt.trophy into t from public.battle_trophies bt where bt.user_id = auth.uid();
	insert into public.coop_queue (user_id, trophy, name, cat, ver)
		values (auth.uid(), coalesce(t, 1000), left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32),
			coalesce(p_ver, 0))
	on conflict (user_id) do update set trophy = excluded.trophy, name = excluded.name,
		cat = excluded.cat, ver = excluded.ver, joined_at = now(), match_id = null, seat = null;
end $$;

create or replace function public.coop_queue_leave()
returns void language sql security definer set search_path = public as $$
	delete from public.coop_queue where user_id = auth.uid() and match_id is null;
$$;

-- 판이 잡혔으면 판 정보(battle_match_info 와 같은 모양), 아직이면 {"waiting": 기다린 초, "near": 같이 설 사람 수}
create or replace function public.coop_queue_poll()
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	me    public.coop_queue;
	m     public.battle_matches;
	wait  numeric;
	grp   uuid[];
	ids   uuid[] := '{}';
	nms   text[] := '{}';
	cts   text[] := '{}';
	trs   int[]  := '{}';
	ai    int[]  := '{}';
	avg_t int;
	r     record;
	u     uuid;
	i     int := 0;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_queue'));
	delete from public.coop_queue q
		where (q.match_id is null and q.joined_at < now() - interval '90 seconds')
		   or q.joined_at < now() - interval '15 minutes';
	select * into me from public.coop_queue q where q.user_id = auth.uid();
	if not found then
		return jsonb_build_object('gone', true);
	end if;
	if me.match_id is not null then
		select * into m from public.battle_matches bm where bm.id = me.match_id;
		return public.battle_match_info(m, auth.uid());
	end if;
	wait := extract(epoch from now() - me.joined_at);
	select array_agg(q.user_id order by q.joined_at) into grp from (
		select q.user_id, q.joined_at from public.coop_queue q
		where q.match_id is null and q.ver = me.ver
		order by (q.user_id = auth.uid()) desc, q.joined_at
		limit 4) q;
	if coalesce(array_length(grp, 1), 0) < 4 and wait < 10 then
		return jsonb_build_object('waiting', round(wait), 'near', coalesce(array_length(grp, 1), 0));
	end if;
	for r in select q.* from public.coop_queue q where q.user_id = any(grp) order by q.joined_at loop
		ids := ids || r.user_id;
		nms := nms || r.name;
		cts := cts || r.cat;
		trs := trs || r.trophy;
	end loop;
	select round(avg(x))::int into avg_t from unnest(trs) x;
	for k in 1 .. 4 - array_length(ids, 1) loop
		ai := ai || greatest(0, avg_t + (floor(random() * 241) - 120)::int);
	end loop;
	insert into public.battle_matches (seed, players, ai_trophies, names, cats, trophies, kind)
		values ((floor(random() * 1073741823) + 1)::int, ids, ai, nms, cts, trs, 'coop')
		returning * into m;
	foreach u in array ids loop
		update public.coop_queue q set match_id = m.id, seat = i where q.user_id = u;
		i := i + 1;
	end loop;
	return public.battle_match_info(m, auth.uid());
end $$;

do $$
declare f text;
begin
	foreach f in array array['coop_queue_join(text, text, int)', 'coop_queue_leave()', 'coop_queue_poll()'] loop
		execute format('revoke execute on function public.%s from public, anon', f);
		execute format('grant execute on function public.%s to authenticated', f);
	end loop;
end $$;

-- 확인: select proname from pg_proc where proname like 'coop_queue_%';  → 3줄

-- ---------------------------------------------------------------------------
-- 싱글 무한모드 최고 층수 순위 (2026-12-12, docs/systems/solo_endless.md) — ops/solo_rank.sql 과 같다.
-- 기록은 scores 의 mode = 'single' · week_id = -1 행. 시즌 초기화(ops/reset_season_ranking.sql)에 함께 비워진다.
-- ---------------------------------------------------------------------------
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


-- =====================================================================
-- 서바이벌 대기룸 (2026-12-13) — ops/coop_room.sql 과 같다. docs/systems/coop.md 6.6절.
-- =====================================================================
-- 서바이벌 대기룸 (2026-12-13 원더 "멀티 대기룸 시스템 적용") — docs/systems/coop.md 6.6절.
-- 매칭을 시작하면 방(coop_rooms)에 들어간다. 빈 방이 없으면 새로 만든다.
--   open  : 사람을 기다린다. 네 명이 차면 · 마지막으로 (방이 열린 / 누가 나간 / 판이 끝난) 뒤 10초가 지나면 빈자리를
--           AI 로 채우고 count 로.
--   count : 5초 뒤 시작. 이 동안 새 사람은 못 들어온다. 누가 나가면 open 으로 돌아가 10초를 다시 센다.
--   play  : 판 중. 판 행은 battle_matches 에 kind = 'coop' 로 만든다(연결 신호 함수를 그대로 쓴다).
--           판을 마친 사람이 coop_room_enter 로 돌아오고, 판 중인 사람이 아무도 없으면 open 으로(10초 다시).
-- 판 중인 사람은 3초마다 coop_room_poll 로 "아직 있다"를 알린다. 소식 없이 6초(방) · 30초(판 중)면 방에서 뺀다.
-- 시간은 clock_timestamp() — 한 거래 안에서도 흐른다. 같은 내용이 schema.sql 맨 끝 "서바이벌 대기룸" 절에 있다.
-- 예전 줄(coop_queue, coop_match.sql)은 옛 앱을 위해 그대로 둔다.

create table if not exists public.coop_rooms (
	id         uuid primary key default gen_random_uuid(),
	ver        int  not null default 0,
	state      text not null default 'open',
	fill_at    timestamptz not null default now() + interval '10 seconds',
	start_at   timestamptz,
	seed       int,
	ai         int[] not null default '{}',
	match_id   uuid references public.battle_matches(id) on delete set null,
	games      int  not null default 0,
	created_at timestamptz not null default now()
);

create table if not exists public.coop_room_members (
	user_id   uuid primary key references auth.users(id) on delete cascade,
	room_id   uuid not null references public.coop_rooms(id) on delete cascade,
	seat      int  not null,
	name      text not null default '',
	cat       text not null default '',
	trophy    int  not null default 1000,
	in_game   boolean not null default false,
	joined_at timestamptz not null default now(),
	seen_at   timestamptz not null default now()
);
create index if not exists coop_room_members_room on public.coop_room_members (room_id);

alter table public.coop_rooms enable row level security;         -- 정책 없음: 아래 함수로만
alter table public.coop_room_members enable row level security;

-- 방을 다시 기다림으로 (누가 나갔다 — 봇 채우는 10초를 처음부터)
create or replace function public.coop_room_reopen(p_room uuid, t timestamptz)
returns void language sql security definer set search_path = public as $$
	update public.coop_rooms set state = 'open', fill_at = t + interval '10 seconds', start_at = null,
		seed = null, ai = '{}'
	where id = p_room and state in ('open', 'count');
$$;

-- 소식이 끊긴 사람을 빼고, 빈 방을 지운다
create or replace function public.coop_room_sweep(t timestamptz)
returns void language plpgsql security definer set search_path = public as $$
declare r uuid;
begin
	for r in
		delete from public.coop_room_members m
		where (not m.in_game and m.seen_at < t - interval '6 seconds')
		   or (m.in_game and m.seen_at < t - interval '30 seconds')
		returning m.room_id
	loop
		perform public.coop_room_reopen(r, t);
	end loop;
	delete from public.coop_rooms ro
		where not exists (select 1 from public.coop_room_members m where m.room_id = ro.id);
end $$;

-- 방 상태 넘기기 (open → count → play → open)
create or replace function public.coop_room_tick(p_room uuid, t timestamptz)
returns void language plpgsql security definer set search_path = public as $$
declare
	ro    public.coop_rooms;
	n     int;
	avg_t int;
	ai_t  int[] := '{}';
	mid   uuid;
	ids   uuid[];
	nms   text[];
	cts   text[];
	trs   int[];
begin
	select * into ro from public.coop_rooms where id = p_room;
	if not found then
		return;
	end if;
	select count(*), round(avg(m.trophy)) into n, avg_t from public.coop_room_members m where m.room_id = p_room;
	if ro.state = 'play' then
		if not exists (select 1 from public.coop_room_members m where m.room_id = p_room and m.in_game) then
			update public.coop_rooms set state = 'open', fill_at = t + interval '10 seconds', start_at = null,
				seed = null, ai = '{}', match_id = null
			where id = p_room;
		end if;
	elsif ro.state = 'open' then
		if n >= 4 or t >= ro.fill_at then
			for k in 1 .. 4 - n loop
				ai_t := ai_t || greatest(0, coalesce(avg_t, 1000) + (floor(random() * 241) - 120)::int);
			end loop;
			update public.coop_rooms set state = 'count', start_at = t + interval '5 seconds',
				seed = (floor(random() * 1073741823) + 1)::int, ai = ai_t
			where id = p_room;
		end if;
	elsif ro.state = 'count' and t >= ro.start_at then
		select array_agg(m.user_id order by m.seat), array_agg(m.name order by m.seat),
			array_agg(m.cat order by m.seat), array_agg(m.trophy order by m.seat)
			into ids, nms, cts, trs
		from public.coop_room_members m where m.room_id = p_room;
		insert into public.battle_matches (seed, players, ai_trophies, names, cats, trophies, kind)
			values (ro.seed, ids, ro.ai, nms, cts, trs, 'coop')
			returning id into mid;
		update public.coop_rooms set state = 'play', match_id = mid, games = games + 1 where id = p_room;
		update public.coop_room_members set in_game = true, seen_at = t where room_id = p_room;
	end if;
end $$;

-- 앱이 보는 방 모양
--   {"room", "state", "fill_in", "start_in", "seed", "ai", "games", "seat",
--    "members": [{"seat", "id", "name", "cat", "trophy", "in_game"}], "game": battle_match_info (판이 시작됐고 내가 판 중일 때)}
create or replace function public.coop_room_view(p_room uuid, me uuid, t timestamptz)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	ro  public.coop_rooms;
	mm  public.coop_room_members;
	bm  public.battle_matches;
	out jsonb;
begin
	select * into ro from public.coop_rooms where id = p_room;
	if not found then
		return jsonb_build_object('gone', true);
	end if;
	select * into mm from public.coop_room_members where user_id = me;
	out := jsonb_build_object('room', ro.id, 'state', ro.state, 'games', ro.games, 'seat', mm.seat,
		'fill_in', greatest(0, extract(epoch from ro.fill_at - t)),
		'start_in', case when ro.start_at is null then null else greatest(0, extract(epoch from ro.start_at - t)) end,
		'seed', ro.seed, 'ai', to_jsonb(ro.ai),
		'members', coalesce((select jsonb_agg(jsonb_build_object('seat', m.seat, 'id', m.user_id, 'name', m.name,
			'cat', m.cat, 'trophy', m.trophy, 'in_game', m.in_game) order by m.seat)
			from public.coop_room_members m where m.room_id = p_room), '[]'::jsonb));
	if ro.state = 'play' and mm.in_game and ro.match_id is not null then
		select * into bm from public.battle_matches where id = ro.match_id;
		if found then
			out := out || jsonb_build_object('game', public.battle_match_info(bm, me));
		end if;
	end if;
	return out;
end $$;

-- 방에 들어가기 · 판을 마치고 돌아오기 (이미 방에 있으면 그 방으로). p_ver = 앱의 서바이벌 규칙 버전.
create or replace function public.coop_room_enter(p_name text, p_cat text, p_ver int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	tr  int;
	rid uuid;
	st  int;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	perform public.coop_room_sweep(t);
	select bt.trophy into tr from public.battle_trophies bt where bt.user_id = auth.uid();
	select m.room_id into rid from public.coop_room_members m where m.user_id = auth.uid();
	if found then
		update public.coop_room_members set name = left(coalesce(p_name, ''), 24), cat = left(coalesce(p_cat, ''), 32),
			trophy = coalesce(tr, trophy), in_game = false, seen_at = t
		where user_id = auth.uid();
	else
		select ro.id into rid from public.coop_rooms ro
		where ro.state = 'open' and ro.ver = coalesce(p_ver, 0)
		  and (select count(*) from public.coop_room_members m where m.room_id = ro.id) < 4
		order by (select count(*) from public.coop_room_members m where m.room_id = ro.id) desc, ro.created_at
		limit 1;
		if rid is null then
			insert into public.coop_rooms (ver, fill_at) values (coalesce(p_ver, 0), t + interval '10 seconds')
				returning id into rid;
		end if;
		select min(s) into st from generate_series(0, 3) s
			where not exists (select 1 from public.coop_room_members m where m.room_id = rid and m.seat = s);
		insert into public.coop_room_members (user_id, room_id, seat, name, cat, trophy, seen_at)
			values (auth.uid(), rid, st, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32),
				coalesce(tr, 1000), t);
	end if;
	perform public.coop_room_tick(rid, t);
	return public.coop_room_view(rid, auth.uid(), t);
end $$;

-- 1초마다(방) · 3초마다(판 중) — 있다고 알리고 방 모양을 받는다. 방에서 빠졌으면 {"gone": true}
create or replace function public.coop_room_poll()
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	rid uuid;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	update public.coop_room_members set seen_at = t where user_id = auth.uid() returning room_id into rid;
	if rid is null then
		return jsonb_build_object('gone', true);
	end if;
	perform public.coop_room_sweep(t);
	perform public.coop_room_tick(rid, t);
	return public.coop_room_view(rid, auth.uid(), t);
end $$;

-- 방에서 나가기 — 남은 사람의 봇 채우는 10초를 처음부터
create or replace function public.coop_room_leave()
returns void language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	rid uuid;
begin
	if auth.uid() is null then
		return;
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	delete from public.coop_room_members where user_id = auth.uid() returning room_id into rid;
	if rid is not null then
		perform public.coop_room_reopen(rid, t);
		delete from public.coop_rooms ro
			where ro.id = rid and not exists (select 1 from public.coop_room_members m where m.room_id = ro.id);
	end if;
end $$;

do $$
declare f text;
begin
	foreach f in array array['coop_room_reopen(uuid, timestamptz)', 'coop_room_sweep(timestamptz)',
			'coop_room_tick(uuid, timestamptz)', 'coop_room_view(uuid, uuid, timestamptz)'] loop
		execute format('revoke execute on function public.%s from public, anon, authenticated', f);
	end loop;
	foreach f in array array['coop_room_enter(text, text, int)', 'coop_room_poll()', 'coop_room_leave()'] loop
		execute format('revoke execute on function public.%s from public, anon', f);
		execute format('grant execute on function public.%s to authenticated', f);
	end loop;
end $$;

-- 확인: select proname from pg_proc where proname like 'coop_room_%';  → 7줄

-- =====================================================================================
-- 우편함 (2026-12-14, docs/systems/mail.md) — ops/mail.sql 과 같은 내용 (운영 적용 2026-12-14)
-- =====================================================================================
--
-- 우편 두 갈래:
--   ① mail 표 — 운영 우편. user_id 가 있으면 개인 우편, null 이면 전체 우편(보낸 시각 전에 가입한 계정만,
--      new_users = true 면 뒤에 가입한 계정도). 받음 표시는 mail_box(우편 × 사람).
--   ② rewards 표 — 주간 랭킹 정산 보상(cron 이 이미 만드는 행). 우편함이 따로 복사하지 않고 미수령 행을
--      그대로 우편으로 보여 준다(id 'r<주>_<모드>'). 받음 = rewards.claimed_at — 옛 앱의 자동 받기와 같은 칸이라
--      어느 쪽으로 받든 한 번만 받는다.
-- 표는 RLS 로 막고(정책 없음) 읽기·받기는 아래 security definer 함수로만 한다. 운영 발송 함수는
-- authenticated 에게 열지 않는다 — SQL Editor(postgres)에서만 부른다.

-- 1) 표 -----------------------------------------------------------------------------
create table if not exists public.mail (
	id         bigserial primary key,
	user_id    uuid references auth.users(id) on delete cascade,  -- null = 전체 우편
	title      text not null,
	body       text not null default '',
	sender     text not null default '운영팀',
	attach     jsonb not null default '{}'::jsonb,
	new_users  boolean not null default false,  -- 전체 우편: 보낸 뒤 가입한 계정도 받나
	created_at timestamptz not null default now(),
	expires_at timestamptz not null default now() + interval '30 days'
);
create index if not exists mail_user_idx on public.mail (user_id, expires_at);

create table if not exists public.mail_box (
	mail_id    bigint not null references public.mail(id) on delete cascade,
	user_id    uuid not null references auth.users(id) on delete cascade,
	claimed_at timestamptz not null default now(),
	primary key (mail_id, user_id)
);

alter table public.mail enable row level security;
alter table public.mail_box enable row level security;

-- 2) 첨부 검사 — 아는 열쇠만: gold · cans · energy (0 이상 정수), cats · gear ({"id": 장수}) ----------------------
create or replace function public.mail_attach_ok(a jsonb)
returns boolean language plpgsql immutable as $$
declare k text; v jsonb; k2 text; v2 jsonb;
begin
	if a is null or jsonb_typeof(a) <> 'object' then
		return false;
	end if;
	for k, v in select * from jsonb_each(a) loop
		if k in ('gold', 'cans', 'energy') then
			if jsonb_typeof(v) <> 'number' or (v::text)::numeric < 0 or (v::text)::numeric <> floor((v::text)::numeric) then
				return false;
			end if;
		elsif k = 'vip_days' then  -- VIP 이용 일수 1~365 (2026-12-14 쿠폰, ops/coupon.sql)
			if jsonb_typeof(v) <> 'number' or (v::text)::numeric < 1 or (v::text)::numeric > 365
					or (v::text)::numeric <> floor((v::text)::numeric) then
				return false;
			end if;
		elsif k in ('cats', 'gear') then
			if jsonb_typeof(v) <> 'object' then
				return false;
			end if;
			for k2, v2 in select * from jsonb_each(v) loop
				if jsonb_typeof(v2) <> 'number' or (v2::text)::numeric < 1 or length(k2) > 32 then
					return false;
				end if;
			end loop;
		else
			return false;
		end if;
	end loop;
	return true;
end $$;

-- 주 w 가 끝난 시각 (다음 주 월요일 00:00 KST) — week_id() 와 같은 기준.
create or replace function public.week_end_at(w int)
returns timestamptz language sql immutable as $$
	select to_timestamp(313200 + (w::bigint + 1) * 604800);
$$;

-- 랭킹 보상 우편의 첨부. 대전·협동(mode 'battle')은 카드가 그 주 대전 냥이라 bcards {week, n}.
create or replace function public.mail_reward_attach(r public.rewards)
returns jsonb language sql immutable as $$
	select jsonb_strip_nulls(jsonb_build_object(
		'gold', nullif(r.gold, 0),
		'cans', nullif(r.cans, 0),
		'bcards', case when r.cards > 0 then jsonb_build_object('week', r.week_id, 'n', r.cards) end));
$$;

-- 랭킹 보상 우편이 남아 있는 기간 (주가 끝난 뒤).
create or replace function public.mail_reward_days()
returns int language sql immutable as $$ select 30 $$;

-- 3) 내 우편 목록 -----------------------------------------------------------------------
-- [{id, kind: 'admin'|'rank', title, body, sender, attach, sent, left, mode, week, rank}] 최근 것부터, 100통까지.
-- sent = 보낸 시각(유닉스 초), left = 남은 초(서버 시계 — 기기 시간과 무관).
create or replace function public.mail_list()
returns json language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); joined timestamptz; out json;
begin
	if me is null then
		return '[]'::json;
	end if;
	select created_at into joined from auth.users where id = me;
	with m as (
		select 'm' || x.id as id, 'admin' as kind, x.title, x.body, x.sender, x.attach,
			x.created_at as sent_at, x.expires_at as exp_at, null::text as mode, null::int as week, null::int as rnk
		from public.mail x
		where (x.user_id = me or (x.user_id is null and (x.new_users or x.created_at >= joined)))
			and x.expires_at > now()
			and not exists (select 1 from public.mail_box b where b.mail_id = x.id and b.user_id = me)
		union all
		select 'r' || r.week_id || '_' || r.mode, 'rank', '', '', '', public.mail_reward_attach(r),
			public.week_end_at(r.week_id),
			public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()),
			r.mode, r.week_id, r.rank
		from public.rewards r
		where r.user_id = me and r.claimed_at is null
			and public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()) > now()
	)
	select coalesce(json_agg(json_build_object(
			'id', id, 'kind', kind, 'title', title, 'body', body, 'sender', sender, 'attach', attach,
			'sent', extract(epoch from sent_at)::bigint,
			'left', greatest(0, extract(epoch from exp_at - now())::bigint),
			'mode', mode, 'week', week, 'rank', rnk) order by sent_at desc), '[]'::json)
		into out
	from (select * from m order by sent_at desc limit 100) t;
	return out;
end $$;

-- 3-1) 받은 것까지 든 우편 목록 (2026-12-15, 새 앱이 부른다 — 옛 앱 0.1.0 (19)까지는 위 mail_list() 그대로) --------
-- [{id, kind: 'admin'|'rank', title, body, sender, attach, sent, left, mode, week, rank, claimed}]
-- 안 받은 것 먼저(최근 것부터), 그 뒤 받은 것(최근 것부터), 합쳐 100통까지.
-- 2026-12-15 원더 "우편은 받으면 바로 사라지지 않게 남겨줘. 보관기간이 끝나면 사라져도 좋아": 받은 우편도
-- 기간(expires_at · 랭킹 보상은 주 끝 + 30일)이 끝날 때까지 claimed = true 로 돌려준다(ops/mail_keep.sql). 옛 앱은 claimed 를 몰라 받은 우편을 다시 [받기]로 세므로 함수를 따로 둔다.
-- sent = 보낸 시각(유닉스 초), left = 남은 초(서버 시계 — 기기 시간과 무관).
create or replace function public.mail_list_kept()
returns json language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); joined timestamptz; out json;
begin
	if me is null then
		return '[]'::json;
	end if;
	select created_at into joined from auth.users where id = me;
	with m as (
		select 'm' || x.id as id, 'admin' as kind, x.title, x.body, x.sender, x.attach,
			x.created_at as sent_at, x.expires_at as exp_at, null::text as mode, null::int as week, null::int as rnk,
			exists (select 1 from public.mail_box b where b.mail_id = x.id and b.user_id = me) as got
		from public.mail x
		where (x.user_id = me or (x.user_id is null and (x.new_users or x.created_at >= joined)))
			and x.expires_at > now()
		union all
		select 'r' || r.week_id || '_' || r.mode, 'rank', '', '', '', public.mail_reward_attach(r),
			public.week_end_at(r.week_id),
			public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()),
			r.mode, r.week_id, r.rank, r.claimed_at is not null
		from public.rewards r
		where r.user_id = me
			and public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()) > now()
	)
	select coalesce(json_agg(json_build_object(
			'id', id, 'kind', kind, 'title', title, 'body', body, 'sender', sender, 'attach', attach,
			'sent', extract(epoch from sent_at)::bigint,
			'left', greatest(0, extract(epoch from exp_at - now())::bigint),
			'mode', mode, 'week', week, 'rank', rnk, 'claimed', got) order by got, sent_at desc), '[]'::json)
		into out
	from (select * from m order by got, sent_at desc limit 100) t;
	return out;
end $$;

-- 4) 받기 — 이번에 받은 것만 돌려준다 [{id, kind, attach, mode, week, rank}]. 이미 받았거나 지났거나 남의 것이면 빠진다.
-- 한 통씩 조건부 insert/update 라 두 기기에서 동시에 눌러도 한 번만 받는다.
create or replace function public.mail_claim(p_ids text[])
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); joined timestamptz; i text; mid bigint; w int; md text;
	got jsonb := '[]'::jsonb; a jsonb; rr public.rewards;
begin
	if me is null or p_ids is null then
		return '[]'::json;
	end if;
	select created_at into joined from auth.users where id = me;
	foreach i in array p_ids[1:100] loop
		if i ~ '^m[0-9]+$' then
			mid := substr(i, 2)::bigint;
			select x.attach into a from public.mail x
			where x.id = mid and x.expires_at > now()
				and (x.user_id = me or (x.user_id is null and (x.new_users or x.created_at >= joined)));
			if found then
				insert into public.mail_box (mail_id, user_id) values (mid, me) on conflict do nothing;
				if found then
					got := got || jsonb_build_object('id', i, 'kind', 'admin', 'attach', a);
				end if;
			end if;
		elsif i ~ '^r[0-9]+_[a-z]+$' then
			w := split_part(substr(i, 2), '_', 1)::int;
			md := split_part(substr(i, 2), '_', 2);
			update public.rewards set claimed_at = now()
			where user_id = me and week_id = w and mode = md and claimed_at is null
				and public.week_end_at(w) + make_interval(days => public.mail_reward_days()) > now()
			returning * into rr;
			if found then
				got := got || jsonb_build_object('id', i, 'kind', 'rank', 'attach', public.mail_reward_attach(rr),
					'mode', md, 'week', w, 'rank', rr.rank);
			end if;
		end if;
	end loop;
	return got::json;
end $$;

-- 5) 운영 발송 (SQL Editor 전용) ----------------------------------------------------------
-- 개인 우편: select public.admin_send_mail('<user uuid>', '제목', '본문', '{"cans": 10}', 30);
create or replace function public.admin_send_mail(p_user uuid, p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_sender text default '운영팀')
returns bigint language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
	if p_user is null or not exists (select 1 from auth.users where id = p_user) then
		raise exception 'no such user %', p_user;
	end if;
	if not public.mail_attach_ok(coalesce(p_attach, '{}'::jsonb)) then
		raise exception 'bad attach %', p_attach;
	end if;
	insert into public.mail (user_id, title, body, sender, attach, expires_at)
	values (p_user, left(p_title, 60), left(coalesce(p_body, ''), 1000), left(coalesce(p_sender, '운영팀'), 24),
		coalesce(p_attach, '{}'::jsonb), now() + make_interval(days => greatest(1, least(coalesce(p_days, 30), 365))))
	returning id into nid;
	return nid;
end $$;

-- 닉네임으로 개인 우편 (같은 이름이 둘 이상이면 보내지 않고 오류 — 그때는 uuid 로).
create or replace function public.admin_send_mail_by_name(p_name text, p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_sender text default '운영팀')
returns bigint language plpgsql security definer set search_path = public as $$
declare n int; u uuid;
begin
	select count(*), min(user_id::text)::uuid into n, u from public.profiles where name = p_name;
	if n <> 1 then
		raise exception 'name % matches % users', p_name, n;
	end if;
	return public.admin_send_mail(u, p_title, p_body, p_attach, p_days, p_sender);
end $$;

-- 전체 우편: select public.admin_broadcast_mail('점검 보상', '불편을 드려 죄송합니다', '{"cans": 5, "energy": 10}', 14);
-- p_new_users = true 면 보낸 뒤 가입한 계정도 기간 안에 받는다(가입 선물 등).
create or replace function public.admin_broadcast_mail(p_title text, p_body text default '',
		p_attach jsonb default '{}'::jsonb, p_days int default 30, p_new_users boolean default false,
		p_sender text default '운영팀')
returns bigint language plpgsql security definer set search_path = public as $$
declare nid bigint;
begin
	if not public.mail_attach_ok(coalesce(p_attach, '{}'::jsonb)) then
		raise exception 'bad attach %', p_attach;
	end if;
	insert into public.mail (user_id, title, body, sender, attach, new_users, expires_at)
	values (null, left(p_title, 60), left(coalesce(p_body, ''), 1000), left(coalesce(p_sender, '운영팀'), 24),
		coalesce(p_attach, '{}'::jsonb), coalesce(p_new_users, false),
		now() + make_interval(days => greatest(1, least(coalesce(p_days, 30), 365))))
	returning id into nid;
	return nid;
end $$;

-- 잘못 보낸 우편 거두기 — 지우지 않고 기간만 끝낸다(이미 받은 사람 몫은 되돌리지 않는다).
create or replace function public.admin_recall_mail(p_id bigint)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	update public.mail set expires_at = now() where id = p_id and expires_at > now();
	get diagnostics n = row_count;
	return n;
end $$;

-- 우편이 몇 명에게 받혔나: select public.admin_mail_stats(12);
create or replace function public.admin_mail_stats(p_id bigint)
returns json language sql stable security definer set search_path = public as $$
	select json_build_object('id', m.id, 'title', m.title, 'to', coalesce(m.user_id::text, 'all'),
		'expires_at', m.expires_at, 'claimed', (select count(*) from public.mail_box b where b.mail_id = m.id))
	from public.mail m where m.id = p_id;
$$;

-- 6) 권한 ------------------------------------------------------------------------------
revoke execute on function public.mail_attach_ok(jsonb) from public, anon;
revoke execute on function public.mail_reward_attach(public.rewards) from public, anon;
revoke execute on function public.admin_send_mail(uuid, text, text, jsonb, int, text) from public, anon, authenticated;
revoke execute on function public.admin_send_mail_by_name(text, text, text, jsonb, int, text) from public, anon, authenticated;
revoke execute on function public.admin_broadcast_mail(text, text, jsonb, int, boolean, text) from public, anon, authenticated;
revoke execute on function public.admin_recall_mail(bigint) from public, anon, authenticated;
revoke execute on function public.admin_mail_stats(bigint) from public, anon, authenticated;
revoke execute on function public.mail_list() from public, anon;
revoke execute on function public.mail_list_kept() from public, anon;
revoke execute on function public.mail_claim(text[]) from public, anon;
grant execute on function public.mail_list() to authenticated;
grant execute on function public.mail_list_kept() to authenticated;
grant execute on function public.mail_claim(text[]) to authenticated;

-- 확인
select (select string_agg(proname, ',' order by proname) from pg_proc
		where proname in ('mail_list', 'mail_claim', 'admin_send_mail', 'admin_send_mail_by_name',
			'admin_broadcast_mail', 'admin_recall_mail', 'admin_mail_stats', 'mail_attach_ok')) as fns,
	public.mail_attach_ok('{"gold": 100, "cans": 5, "energy": 10, "cats": {"char17": 3}, "gear": {"beam": 1}}') as ok_attach,
	public.mail_attach_ok('{"gems": 1}') as bad_attach,
	(select count(*) from public.rewards where claimed_at is null) as open_rewards;


-- =====================================================================
-- 다른 유저의 장비 모습 (2026-12-14) — ops/coop_gear.sql 과 같다. docs/systems/coop.md 6.7절.
-- =====================================================================
-- 다른 유저의 장비 모습 (2026-12-14 원더 "대기실, 플레이 등에서 다른 유저의 장비 아이템도 모습에 보이도록")
-- — docs/systems/coop.md 6.7절. ops/coop_room.sql 뒤에 돌린다(그 함수 셋을 덮어쓴다). 여러 번 돌려도 된다.
-- 앱은 방에 들어갈 때 든 장비 한 줄 "<무기 id>:<단계>"(맨손 "")를 p_gear 로 보내고, 대기룸 members[].gear ·
-- 판 정보(battle_match_info) gears[] 로 받아 다른 유저 냥이에 그린다. p_gear 를 안 보내는 예전 앱은 '' (맨손).
-- AI 장비는 서버가 정하지 않는다 — 앱이 판 씨앗으로 같은 값을 낸다(CoopRules.bot_gear).

alter table public.coop_room_members add column if not exists gear text not null default '';
alter table public.battle_matches add column if not exists gears text[] not null default '{}';

create or replace function public.battle_match_info(m public.battle_matches, me uuid)
returns jsonb language sql stable as $$
	select jsonb_build_object(
		'match', m.id, 'seed', m.seed,
		'seat', array_position(m.players, me) - 1,
		'ids', to_jsonb(m.players), 'names', to_jsonb(m.names), 'cats', to_jsonb(m.cats),
		'trophies', to_jsonb(m.trophies), 'ai', to_jsonb(m.ai_trophies), 'gears', to_jsonb(m.gears));
$$;

create or replace function public.coop_room_tick(p_room uuid, t timestamptz)
returns void language plpgsql security definer set search_path = public as $$
declare
	ro    public.coop_rooms;
	n     int;
	avg_t int;
	ai_t  int[] := '{}';
	mid   uuid;
	ids   uuid[];
	nms   text[];
	cts   text[];
	trs   int[];
	grs   text[];
begin
	select * into ro from public.coop_rooms where id = p_room;
	if not found then
		return;
	end if;
	select count(*), round(avg(m.trophy)) into n, avg_t from public.coop_room_members m where m.room_id = p_room;
	if ro.state = 'play' then
		if not exists (select 1 from public.coop_room_members m where m.room_id = p_room and m.in_game) then
			update public.coop_rooms set state = 'open', fill_at = t + interval '10 seconds', start_at = null,
				seed = null, ai = '{}', match_id = null
			where id = p_room;
		end if;
	elsif ro.state = 'open' then
		if n >= 4 or t >= ro.fill_at then
			for k in 1 .. 4 - n loop
				ai_t := ai_t || greatest(0, coalesce(avg_t, 1000) + (floor(random() * 241) - 120)::int);
			end loop;
			update public.coop_rooms set state = 'count', start_at = t + interval '5 seconds',
				seed = (floor(random() * 1073741823) + 1)::int, ai = ai_t
			where id = p_room;
		end if;
	elsif ro.state = 'count' and t >= ro.start_at then
		select array_agg(m.user_id order by m.seat), array_agg(m.name order by m.seat),
			array_agg(m.cat order by m.seat), array_agg(m.trophy order by m.seat),
			array_agg(m.gear order by m.seat)
			into ids, nms, cts, trs, grs
		from public.coop_room_members m where m.room_id = p_room;
		insert into public.battle_matches (seed, players, ai_trophies, names, cats, trophies, gears, kind)
			values (ro.seed, ids, ro.ai, nms, cts, trs, grs, 'coop')
			returning id into mid;
		update public.coop_rooms set state = 'play', match_id = mid, games = games + 1 where id = p_room;
		update public.coop_room_members set in_game = true, seen_at = t where room_id = p_room;
	end if;
end $$;

create or replace function public.coop_room_view(p_room uuid, me uuid, t timestamptz)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	ro  public.coop_rooms;
	mm  public.coop_room_members;
	bm  public.battle_matches;
	out jsonb;
begin
	select * into ro from public.coop_rooms where id = p_room;
	if not found then
		return jsonb_build_object('gone', true);
	end if;
	select * into mm from public.coop_room_members where user_id = me;
	out := jsonb_build_object('room', ro.id, 'state', ro.state, 'games', ro.games, 'seat', mm.seat,
		'fill_in', greatest(0, extract(epoch from ro.fill_at - t)),
		'start_in', case when ro.start_at is null then null else greatest(0, extract(epoch from ro.start_at - t)) end,
		'seed', ro.seed, 'ai', to_jsonb(ro.ai),
		'members', coalesce((select jsonb_agg(jsonb_build_object('seat', m.seat, 'id', m.user_id, 'name', m.name,
			'cat', m.cat, 'gear', m.gear, 'trophy', m.trophy, 'in_game', m.in_game) order by m.seat)
			from public.coop_room_members m where m.room_id = p_room), '[]'::jsonb));
	if ro.state = 'play' and mm.in_game and ro.match_id is not null then
		select * into bm from public.battle_matches where id = ro.match_id;
		if found then
			out := out || jsonb_build_object('game', public.battle_match_info(bm, me));
		end if;
	end if;
	return out;
end $$;

-- p_gear 가 붙어 함수 모양이 바뀐다 — 예전 모양(text, text, int)을 지우고 새로 만든다. 예전 앱은 이름 붙은 인자
-- 셋으로 부르고 p_gear 는 기본값 '' 로 채워진다.
drop function if exists public.coop_room_enter(text, text, int);
create or replace function public.coop_room_enter(p_name text, p_cat text, p_ver int, p_gear text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	tr  int;
	rid uuid;
	st  int;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	perform public.coop_room_sweep(t);
	select bt.trophy into tr from public.battle_trophies bt where bt.user_id = auth.uid();
	select m.room_id into rid from public.coop_room_members m where m.user_id = auth.uid();
	if found then
		update public.coop_room_members set name = left(coalesce(p_name, ''), 24), cat = left(coalesce(p_cat, ''), 32),
			gear = left(coalesce(p_gear, ''), 16), trophy = coalesce(tr, trophy), in_game = false, seen_at = t
		where user_id = auth.uid();
	else
		select ro.id into rid from public.coop_rooms ro
		where ro.state = 'open' and ro.ver = coalesce(p_ver, 0)
		  and (select count(*) from public.coop_room_members m where m.room_id = ro.id) < 4
		order by (select count(*) from public.coop_room_members m where m.room_id = ro.id) desc, ro.created_at
		limit 1;
		if rid is null then
			insert into public.coop_rooms (ver, fill_at) values (coalesce(p_ver, 0), t + interval '10 seconds')
				returning id into rid;
		end if;
		select min(s) into st from generate_series(0, 3) s
			where not exists (select 1 from public.coop_room_members m where m.room_id = rid and m.seat = s);
		insert into public.coop_room_members (user_id, room_id, seat, name, cat, gear, trophy, seen_at)
			values (auth.uid(), rid, st, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32),
				left(coalesce(p_gear, ''), 16), coalesce(tr, 1000), t);
	end if;
	perform public.coop_room_tick(rid, t);
	return public.coop_room_view(rid, auth.uid(), t);
end $$;

revoke execute on function public.coop_room_tick(uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.coop_room_view(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.coop_room_enter(text, text, int, text) from public, anon;
grant execute on function public.coop_room_enter(text, text, int, text) to authenticated;

-- 확인: select pg_get_function_identity_arguments(oid) from pg_proc where proname = 'coop_room_enter';
--       → p_name text, p_cat text, p_ver integer, p_gear text   (한 줄)

-- =====================================================================================
-- 쿠폰 (2026-12-14, docs/systems/coupon.md) — ops/coupon.sql 과 같은 내용(첨부 검사 vip_days 는 위 우편함 절에 있다).
-- 앱: redeem_coupon(코드) → 통과하면 '쿠폰 보상' 개인 우편. 운영: admin_create_coupon · admin_make_coupons · admin_disable_coupon · admin_coupon_stats.
-- =====================================================================================
-- 1) 표 -----------------------------------------------------------------------------
create table if not exists public.coupon (
	code       text primary key check (code ~ '^[A-Z0-9]{4,16}$'),  -- 대문자·숫자 4~16자 (정규화한 꼴)
	rewards    jsonb not null,                                       -- 우편 첨부 형식 그대로 (mail_attach_ok)
	max_uses   int check (max_uses is null or max_uses >= 1),        -- null = 무제한
	used_count int not null default 0,
	starts_at  timestamptz not null default now(),
	expires_at timestamptz not null default now() + interval '30 days',
	active     boolean not null default true,
	memo       text not null default '',
	created_at timestamptz not null default now()
);

create table if not exists public.coupon_use (
	code    text not null references public.coupon(code) on delete cascade,
	user_id uuid not null references auth.users(id) on delete cascade,
	used_at timestamptz not null default now(),
	mail_id bigint,
	unique (code, user_id)  -- 한 계정은 한 쿠폰을 한 번만
);

-- 틀린 시도 기록 (무차별 대입 막기) — 1분 5번 · 하루 30번 (제안값, coupon_try_limits()).
create table if not exists public.coupon_try (
	user_id uuid not null references auth.users(id) on delete cascade,
	at      timestamptz not null default now()
);
create index if not exists coupon_try_user_idx on public.coupon_try (user_id, at);

alter table public.coupon enable row level security;
alter table public.coupon_use enable row level security;
alter table public.coupon_try enable row level security;

-- 2) 도우미 -------------------------------------------------------------------------
-- 입력을 정규화: 공백·하이픈 빼고 대문자.
create or replace function public.coupon_norm(p text)
returns text language sql immutable as $$
	select upper(regexp_replace(coalesce(p, ''), '[\s\-]', '', 'g'));
$$;

-- 틀린 시도 한도 {per_min, per_day} (제안값).
create or replace function public.coupon_try_limits()
returns int[] language sql immutable as $$ select array[5, 30] $$;

-- 3) 쓰기 (앱이 부른다) ----------------------------------------------------------------
-- 돌려주는 값: {"result": ok | not_found | expired | not_started | used_up | already_used | need_login | too_many,
--              "mail_id": 보낸 우편 번호(ok 일 때), "rewards": 첨부(ok 일 때)}
create or replace function public.redeem_coupon(p_code text)
returns json language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); c text := public.coupon_norm(p_code); row public.coupon; lim int[] := public.coupon_try_limits();
	res text; nid bigint;
begin
	if me is null then
		return json_build_object('result', 'need_login');
	end if;
	if (select count(*) from public.coupon_try where user_id = me and at > now() - interval '1 minute') >= lim[1]
			or (select count(*) from public.coupon_try where user_id = me and at > now() - interval '1 day') >= lim[2] then
		return json_build_object('result', 'too_many');
	end if;
	if c ~ '^[A-Z0-9]{4,16}$' then
		select * into row from public.coupon where code = c for update;  -- 같은 쿠폰을 동시에 쓰면 차례로
	end if;
	if row.code is null or not row.active then
		res := 'not_found';
	elsif now() < row.starts_at then
		res := 'not_started';
	elsif now() >= row.expires_at then
		res := 'expired';
	elsif exists (select 1 from public.coupon_use where code = c and user_id = me) then
		res := 'already_used';
	elsif row.max_uses is not null and row.used_count >= row.max_uses then
		res := 'used_up';
	end if;
	if res is not null then
		if res = 'not_found' then  -- 없는 코드만 시도로 센다 (이미 쓴 쿠폰을 다시 눌러도 막히지 않게)
			insert into public.coupon_try (user_id) values (me);
			delete from public.coupon_try where at < now() - interval '2 days';  -- 오래된 시도 기록 정리
		end if;
		return json_build_object('result', res);
	end if;
	nid := public.admin_send_mail(me, '쿠폰 보상', '쿠폰 ' || c || ' 보상이에요', row.rewards, 30, '쿠폰');
	insert into public.coupon_use (code, user_id, mail_id) values (c, me, nid);
	update public.coupon set used_count = used_count + 1 where code = c;
	return json_build_object('result', 'ok', 'mail_id', nid, 'rewards', row.rewards);
end $$;

-- 4) 운영 (SQL Editor 전용) ----------------------------------------------------------
-- 한 코드 여럿이 쓰기: select public.admin_create_coupon('WELCOME2027', '{"cans": 30}', null, now(), now() + interval '30 days', '출시 기념');
create or replace function public.admin_create_coupon(p_code text, p_rewards jsonb, p_max_uses int default null,
		p_starts_at timestamptz default now(), p_expires_at timestamptz default now() + interval '30 days',
		p_memo text default '')
returns text language plpgsql security definer set search_path = public as $$
declare c text := public.coupon_norm(p_code);
begin
	if c !~ '^[A-Z0-9]{4,16}$' then
		raise exception 'bad code % (대문자·숫자 4~16자)', p_code;
	end if;
	if not public.mail_attach_ok(coalesce(p_rewards, '{}'::jsonb)) or p_rewards = '{}'::jsonb then
		raise exception 'bad rewards %', p_rewards;
	end if;
	if p_expires_at <= coalesce(p_starts_at, now()) then
		raise exception 'expires_at must be after starts_at';
	end if;
	insert into public.coupon (code, rewards, max_uses, starts_at, expires_at, memo)
	values (c, p_rewards, p_max_uses, coalesce(p_starts_at, now()), p_expires_at, left(coalesce(p_memo, ''), 200));
	return c;
end $$;

-- 1회용 코드 여러 개: select unnest(public.admin_make_coupons(100, '{"gold": 3000}', now() + interval '60 days', '이벤트 당첨', 'EV'));
-- 글자는 헷갈리는 0·O·1·I 를 뺀 32자. p_len = 접두어 포함 길이(기본 10).
create or replace function public.admin_make_coupons(p_count int, p_rewards jsonb,
		p_expires_at timestamptz default now() + interval '30 days', p_memo text default '',
		p_prefix text default '', p_len int default 10)
returns text[] language plpgsql security definer set search_path = public as $$
declare abc text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; out text[] := '{}'; c text; pre text := public.coupon_norm(p_prefix);
	tries int := 0;
begin
	if p_count < 1 or p_count > 10000 then
		raise exception 'count 1..10000';
	end if;
	if p_len < length(pre) + 6 or p_len > 16 then
		raise exception 'len must be prefix + 6 .. 16';
	end if;
	while coalesce(array_length(out, 1), 0) < p_count loop
		tries := tries + 1;
		if tries > p_count * 20 then
			raise exception 'too many collisions';
		end if;
		c := pre;
		for i in 1 .. p_len - length(pre) loop
			c := c || substr(abc, 1 + floor(random() * 32)::int, 1);
		end loop;
		begin
			perform public.admin_create_coupon(c, p_rewards, 1, now(), p_expires_at, p_memo);
			out := out || c;
		exception when unique_violation then
			null;  -- 겹치면 다시
		end;
	end loop;
	return out;
end $$;

-- 쿠폰 끄기 (지우지 않는다 — 이미 받은 몫은 그대로, 이후 입력은 not_found).
create or replace function public.admin_disable_coupon(p_code text)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	update public.coupon set active = false where code = public.coupon_norm(p_code) and active;
	get diagnostics n = row_count;
	return n;
end $$;

-- 쿠폰 현황.
create or replace function public.admin_coupon_stats(p_code text)
returns json language sql stable security definer set search_path = public as $$
	select json_build_object('code', c.code, 'active', c.active, 'used', c.used_count, 'max', c.max_uses,
		'starts_at', c.starts_at, 'expires_at', c.expires_at, 'rewards', c.rewards, 'memo', c.memo)
	from public.coupon c where c.code = public.coupon_norm(p_code);
$$;

-- 5) 권한 ------------------------------------------------------------------------------
revoke execute on function public.mail_attach_ok(jsonb) from public, anon;
revoke execute on function public.coupon_norm(text) from public, anon;
revoke execute on function public.coupon_try_limits() from public, anon;
revoke execute on function public.admin_create_coupon(text, jsonb, int, timestamptz, timestamptz, text) from public, anon, authenticated;
revoke execute on function public.admin_make_coupons(int, jsonb, timestamptz, text, text, int) from public, anon, authenticated;
revoke execute on function public.admin_disable_coupon(text) from public, anon, authenticated;
revoke execute on function public.admin_coupon_stats(text) from public, anon, authenticated;
revoke execute on function public.redeem_coupon(text) from public, anon;
grant execute on function public.redeem_coupon(text) to authenticated;


-- ---------------------------------------------------------------------------
-- 멀티 주간 보상 뒤 트로피 한 등급 내리기 (2026-12-14, docs/systems/battle.md 4.2절). 운영 반영: ops/week_drop.sql
-- (이 절은 위 "4인 대전 트로피"·"우편함" 절 뒤에 있어야 한다 — battle_trophies · mail 표를 쓴다.)
-- ---------------------------------------------------------------------------

alter table public.battle_trophies add column if not exists drop_week int not null default -1;

create table if not exists public.battle_week_drop (
	user_id    uuid not null references auth.users(id) on delete cascade,
	week_id    int  not null,
	before     int  not null,
	after      int  not null,
	created_at timestamptz not null default now(),
	primary key (user_id, week_id)
);
alter table public.battle_week_drop enable row level security;
-- 정책 없음 = 앱은 못 읽는다(운영툴 adm_* · SQL Editor 로만).

-- 한 등급 내린 값 (battle_rules.gd week_drop 과 같은 식).
create or replace function public.battle_week_drop_to(t int)
returns int language sql immutable as $$
	select case
		when t >= 2400 then 2000
		when t >= 2000 then 1600
		when t >= 1600 then 1200
		when t >= 1200 then 1000
		else t end;
$$;

create or replace function public.battle_tier_name(t int)
returns text language sql immutable as $$
	select case
		when t >= 2400 then '신'
		when t >= 2000 then '초인'
		when t >= 1600 then '고수'
		when t >= 1200 then '중수'
		else '평민' end;
$$;

-- w = 막 시작한 주(week_id()). 내린 계정 수를 돌려준다.
create or replace function public.battle_week_drop(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	with cand as (
		select bt.user_id, bt.trophy as before, public.battle_week_drop_to(bt.trophy) as after
		from public.battle_trophies bt
		where bt.drop_week < w and public.battle_week_drop_to(bt.trophy) < bt.trophy
		for update
	), upd as (
		update public.battle_trophies bt set trophy = c.after, drop_week = w
		from cand c where bt.user_id = c.user_id
		returning bt.user_id
	), logged as (
		insert into public.battle_week_drop (user_id, week_id, before, after)
		select c.user_id, w, c.before, c.after from cand c
		on conflict (user_id, week_id) do nothing
		returning user_id, before, after
	)
	insert into public.mail (user_id, title, body, sender, attach, expires_at)
	select l.user_id, '새 주 트로피 조정',
		format('새 주가 시작돼 트로피가 %s 시작점 %s(으)로 조정됐어요. (%s → %s)',
			public.battle_tier_name(l.after), l.after, l.before, l.after),
		'트로피 등급', '{}'::jsonb, now() + interval '7 days'
	from logged l;
	get diagnostics n = row_count;
	return n;
end $$;

revoke execute on function public.battle_week_drop(int) from public, anon, authenticated;
revoke execute on function public.battle_week_drop_to(int) from public, anon;
revoke execute on function public.battle_tier_name(int) from public, anon;

-- 주간 정산 cron 하나에 이어 붙인다: 정산(보상) 먼저, 그다음 내리기.
select cron.unschedule('cattris-battle-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-battle-weekly-settle');
select cron.schedule('cattris-battle-weekly-settle', '6 15 * * 0',
	$$ select public.battle_settle_week(public.week_id() - 1); select public.battle_week_drop(public.week_id()); $$);



-- ============================================================================
-- ops/multi_trophy_elo.sql (2026-12-16) — 멀티 트로피에 상대 트로피 반영. 위 battle_delta · coop_submit 을 덮어쓴다.
-- ============================================================================
-- 멀티(서바이벌·대전) 트로피에 상대 트로피를 반영 (2026-12-16 원더 "1,2,3,4등 고정 점수 차감이 아닌 매칭된 유저의
-- 점수를 영향으로 · 낮은 유저가 높은 유저와 하면 져도 덜 깎이고 이기면 많이 오름 · 반대도 · 비슷하면 지금 밸런스").
-- docs/systems/battle.md 4절. 앱 battle_rules.gd trophy_delta() 와 같은 식이어야 한다.
--
--   e      = 상대들과의 평균 기대 승률. 사람 상대 = 1 / (1 + 10^((상대 − 나) / 800)), AI 상대 = 0.5(트로피를 보지 않는다)
--   증감   = (이긴 몫[순위] × clamp(2(1−e), 0.2, 1.8) − 진 몫[순위] × clamp(2e, 0.2, 1.8)) × AI 몫 평균(사람 1 · AI 0.5)
--   이긴 몫 = 15 · 10 · 5 · 0, 진 몫 = 0 · 5 · 10 · 12.5 (1~4위) → 같은 점수면 +15 · +5 · −5 · −13
--   (2026-12-16 2차 원더 "점수 변동량이 너무 커. 반으로 줄이자 +,- 모두 반값으로" — 처음 값의 절반)
--   평민(1200 미만)은 잃을 때 절반, 0 아래 없음, 반올림은 0 에서 먼 쪽(GDScript round 와 같다).
--
-- 서바이벌(coop_submit)은 이제 판 id(p_match)를 받아 그 판 battle_matches.trophies(판을 만들 때의 사람 트로피)를 읽는다.
-- 판 id 를 안 보내는 예전 앱 · 혼자 판 · 검사에 안 맞는 판 id 는 예전처럼 AI 셋(= 같은 점수 · 절반)으로 친다.
-- 같은 판 id 로는 한 번만 반영한다(coop_trophy_log.match_id) — 지난 판 id 를 다시 써서 높은 상대 몫을 받지 못하게.
-- 지우는 데이터 없음. 여러 번 돌려도 된다. 실행: Supabase cattris → SQL Editor 에 통째로 붙여 Run. 확인: 맨 아래.

-- 1) 증감 식 — 대전 정산(battle_settle)과 서바이벌이 함께 쓴다. 모양(인자)은 그대로.
create or replace function public.battle_delta(mine int, p_rank int, opp int[], opp_ai boolean[])
returns int language plpgsql immutable as $$
declare
	r      int := greatest(1, least(4, coalesce(p_rank, 4)));
	win_w  float8 := (array[15, 10, 5, 0]::float8[])[greatest(1, least(4, coalesce(p_rank, 4)))];
	loss_w float8 := (array[0, 5, 10, 12.5]::float8[])[greatest(1, least(4, coalesce(p_rank, 4)))];
	n      int := coalesce(array_length(opp, 1), 0);
	e      float8 := 0;
	share  float8 := 0;
	win_f  float8;
	loss_f float8;
	d      float8;
begin
	if n = 0 then
		return 0;
	end if;
	for i in 1 .. n loop
		if coalesce(opp_ai[i], true) then
			e := e + 0.5;
			share := share + 0.5;
		else
			e := e + 1.0 / (1.0 + power(10.0::float8, ((opp[i] - mine) / 800.0)::float8));
			share := share + 1.0;
		end if;
	end loop;
	e := e / n;
	win_f := greatest(0.2, least(1.8, 2.0 * (1.0 - e)));
	loss_f := greatest(0.2, least(1.8, 2.0 * e));
	d := (win_w * win_f - loss_w * loss_f) * share / n;
	if d < 0 and mine < 1200 then
		d := d / 2.0;
	end if;
	-- round half away from zero (GDScript round() 과 같다)
	return greatest((sign(d) * floor(abs(d) + 0.5))::int, -mine);
end $$;

-- 2) 서바이벌 판 기록에 판 id
alter table public.coop_trophy_log add column if not exists match_id uuid;
create index if not exists coop_trophy_log_match on public.coop_trophy_log (user_id, match_id) where match_id is not null;

-- 3) 판 id 로 증감 — 쓸 수 없는 판이면 null (그러면 coop_delta 로 AI 셋).
--    쓸 수 있는 판: 서바이벌 판(kind = 'coop') · 내가 그 판 사람 · 6시간 안에 만든 판 · 이 판으로 아직 안 받음.
--    상대 = 판의 다른 사람(판을 만들 때 트로피) + 남은 자리는 AI(나와 같은 점수로 친다).
create or replace function public.coop_delta_match(mine int, p_place int, p_match uuid, me uuid)
returns int language plpgsql stable security definer set search_path = public as $$
declare
	m    public.battle_matches;
	opp  int[] := '{}';
	ai   boolean[] := '{}';
	k    int;
begin
	if p_match is null or me is null then
		return null;
	end if;
	select * into m from public.battle_matches where id = p_match;
	if not found or m.kind <> 'coop' or not (me = any(m.players))
			or m.created_at < now() - interval '6 hours' then
		return null;
	end if;
	if exists (select 1 from public.coop_trophy_log l where l.user_id = me and l.match_id = p_match) then
		return null;
	end if;
	for k in 1 .. coalesce(array_length(m.players, 1), 0) loop
		if m.players[k] <> me then
			opp := opp || coalesce(m.trophies[k], mine);
			ai := ai || false;
		end if;
	end loop;
	while coalesce(array_length(opp, 1), 0) < 3 loop
		opp := opp || mine;
		ai := ai || true;
	end loop;
	return public.battle_delta(coalesce(mine, 1000), greatest(1, least(4, coalesce(p_place, 4))), opp, ai);
end $$;
revoke execute on function public.coop_delta_match(int, int, uuid, uuid) from public, anon, authenticated;

-- 4) 판 끝 — p_match(판 id)를 더 받는다. 예전 앱은 이름 붙은 인자 넷으로 불러 p_match 가 null 이 된다.
drop function if exists public.coop_submit(int, int, text, text);
create or replace function public.coop_submit(p_floors int, p_place int, p_name text, p_cat text,
		p_match uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	f     int := greatest(0, least(coalesce(p_floors, 0), 5000));
	pl    int := greatest(1, least(coalesce(p_place, 4), 4));
	me    uuid := auth.uid();
	cur   int;
	d     int := 0;
	dm    int;
	used  uuid := null;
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
	insert into public.battle_trophies (user_id, name, cat)
		values (me, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set name = excluded.name, cat = excluded.cat;
	select bt.trophy into cur from public.battle_trophies bt where bt.user_id = me for update;
	if not exists (select 1 from public.coop_trophy_log l
			where l.user_id = me and l.created_at > now() - interval '45 seconds') then
		dm := public.coop_delta_match(cur, pl, p_match, me);
		if dm is not null then
			d := dm;
			used := p_match;
		else
			d := public.coop_delta(cur, f, pl);
		end if;
	end if;
	t := greatest(cur + d, 0);
	update public.battle_trophies set trophy = t, best = greatest(best, t),
		updated_at = case when d <> 0 then now() else updated_at end
		where user_id = me;
	insert into public.coop_trophy_log (user_id, floors, place, delta, trophy, match_id)
		values (me, f, pl, t - cur, t, used);
	return jsonb_build_object('trophy', t, 'delta', t - cur);
end $$;
revoke execute on function public.coop_submit(int, int, text, text, uuid) from public, anon;
grant execute on function public.coop_submit(int, int, text, text, uuid) to authenticated;

notify pgrst, 'reload schema';




-- ============================================================================
-- ops/coop_submit_guard.sql (2026-12-17) — 서바이벌 트로피 농사 막기 · 판 id 단위 중복 막기. 위 coop_submit 을 덮어쓴다.
-- ============================================================================
alter table public.coop_trophy_log add column if not exists match_id uuid;
create index if not exists coop_trophy_log_match on public.coop_trophy_log (user_id, match_id) where match_id is not null;
create index if not exists coop_trophy_log_match_place on public.coop_trophy_log (match_id, place) where match_id is not null;

create or replace function public.coop_submit(p_floors int, p_place int, p_name text, p_cat text,
		p_match uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	f     int := greatest(0, least(coalesce(p_floors, 0), 5000));
	pl    int := greatest(1, least(coalesce(p_place, 4), 4));
	me    uuid := auth.uid();
	cur   int;
	d     int := 0;
	t     int;
	mid   uuid := null;
	used  uuid := null;
	made  timestamptz;
	pls   uuid[];
	trs   int[];
	opp   int[] := '{}';
	ai    boolean[] := '{}';
	why   text := 'none';
	k     int;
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
	insert into public.battle_trophies (user_id, name, cat)
		values (me, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32))
	on conflict (user_id) do update set name = excluded.name, cat = excluded.cat;
	select bt.trophy into cur from public.battle_trophies bt where bt.user_id = me for update;

	-- 판 고르기 — 앱이 보낸 판 id, 없으면(옛 앱) 내가 든 30분 안의 아직 안 받은 가장 최근 서바이벌 판
	if p_match is not null then
		select m.id into mid from public.battle_matches m
			where m.id = p_match and m.kind = 'coop' and me = any(m.players)
				and m.created_at > now() - interval '6 hours';
		if mid is not null and exists (select 1 from public.coop_trophy_log l
				where l.user_id = me and l.match_id = mid) then
			mid := null;
			why := 'used';
		end if;
	else
		select m.id into mid from public.battle_matches m
			where m.kind = 'coop' and me = any(m.players) and m.created_at > now() - interval '30 minutes'
				and not exists (select 1 from public.coop_trophy_log l where l.user_id = me and l.match_id = m.id)
			order by m.created_at desc limit 1;
	end if;

	if mid is not null then
		why := 'match';
		perform pg_advisory_xact_lock(hashtext('coop_submit:' || mid::text));
		select m.created_at, m.players, m.trophies into made, pls, trs from public.battle_matches m where m.id = mid;
		-- 같은 판 다른 사람이 이미 낸 등수면 다음 빈 등수로
		while pl < 4 and exists (select 1 from public.coop_trophy_log l
				where l.match_id = mid and l.user_id <> me and l.place = pl) loop
			pl := pl + 1;
		end loop;
		for k in 1 .. coalesce(array_length(pls, 1), 0) loop
			if pls[k] <> me then
				opp := opp || coalesce(trs[k], cur);
				ai := ai || false;
			end if;
		end loop;
		while coalesce(array_length(opp, 1), 0) < 3 loop
			opp := opp || cur;
			ai := ai || true;
		end loop;
		d := public.battle_delta(coalesce(cur, 1000), pl, opp, ai);
		if d > 0 and made > now() - interval '20 seconds' then
			d := 0;  -- 판을 만들자마자 낸 1·2위는 믿지 않는다
		end if;
		used := mid;
	end if;

	t := greatest(cur + d, 0);
	update public.battle_trophies set trophy = t, best = greatest(best, t),
		updated_at = case when d <> 0 then now() else updated_at end
		where user_id = me;
	insert into public.coop_trophy_log (user_id, floors, place, delta, trophy, match_id)
		values (me, f, pl, t - cur, t, used);
	return jsonb_build_object('trophy', t, 'delta', t - cur, 'place', pl, 'why', why);
end $$;
revoke execute on function public.coop_submit(int, int, text, text, uuid) from public, anon;
grant execute on function public.coop_submit(int, int, text, text, uuid) to authenticated;

notify pgrst, 'reload schema';

-- 확인: 인자 모양 · 새 줄(why·place)이 들어갔는가 · 45초 규칙이 빠졌는가
select
	(select string_agg(pg_get_function_identity_arguments(oid), ' | ') from pg_proc where proname = 'coop_submit') as submit_args,
	position('''why''' in pg_get_functiondef('public.coop_submit(int,int,text,text,uuid)'::regprocedure)) > 0 as has_why,
	position('45 seconds' in pg_get_functiondef('public.coop_submit(int,int,text,text,uuid)'::regprocedure)) = 0 as no_45s;



-- ============================================================================
-- ops/biweekly.sql (2026-12-14, 운영 적용 2026-12-14) — 2주 단위 week_id · 정산 cron. 위의 매주 cron(cattris-weekly-settle ·
-- cattris-weekly-history · cattris-battle-weekly-settle)과 week_id · week_end_at · multi_week_last · scores_guard 를 덮어쓴다.
-- docs/systems/service_plan.md. (2026-12-17 코드리뷰: schema.sql 에 빠져 있어 운영과 달랐다 — 그대로 옮겨 붙임)
-- ============================================================================
-- 2주 단위 운영 (2026-12-14 원더: "모든 로테이션은 2주 단위로 진행. 멀티 순위 보상도 2주단위.")
-- 2026-12-14(월, 주 번호 2971)부터 (처음엔 12/21·2972 로 넣었다가 같은 날 원더 "월요일부터 바뀐걸로 치고 적용"으로 당김) week_id() 는 **2주 기간의 첫 주 번호**(2971, 2974, …)를 돌려준다.
-- 클라이언트 core/scripts/service_plan.gd (START_WEEK·PERIOD_WEEKS) 와 같은 값이어야 한다. 명세 docs/systems/service_plan.md.
-- 여러 번 실행해도 된다.

-- 1) 주 번호 -----------------------------------------------------------------------------------------
create or replace function public.week_raw(ts timestamptz default now())
returns int language sql stable as $$
  select ((extract(epoch from ts)::bigint - 313200) / 604800)::int;
$$;

create or replace function public.week_period(w int)
returns int language sql immutable as $$
  select case when w < 2971 then w else w - ((w - 2971) % 2) end;
$$;

-- 바로 앞 기간 (2971 → 2970, 2973 → 2971)
create or replace function public.week_prev(w int)
returns int language sql immutable as $$
  select case when public.week_period(w) <= 2971 then public.week_period(w) - 1 else public.week_period(w) - 2 end;
$$;

create or replace function public.week_id(ts timestamptz default now())
returns int language sql stable as $$
  select public.week_period(public.week_raw(ts));
$$;

-- 기간이 끝나는 시각 (다음 기간 월요일 00:00 KST). 우편 보관 기한·멀티 순위 범위가 쓴다.
create or replace function public.week_end_at(w int)
returns timestamptz language sql immutable as $$
  select to_timestamp(313200 + (public.week_period(w)::bigint + case when w >= 2971 then 2 else 1 end) * 604800);
$$;

-- 2) 기간 범위를 쓰는 함수 고치기 (운영 정의를 그대로 받아 그 줄만 바꾼다) -------------------------------
do $do$
declare d text;
begin
	d := pg_get_functiondef('public.multi_week_last(int)'::regprocedure);
	d := replace(d, 'to_timestamp((w::bigint + 1) * 604800 + 313200)', 'public.week_end_at(w)');
	execute d;

	-- 랭킹 기록: 옛 앱(1주 번호)이 기간 둘째 주 번호를 보내도 기간 번호로 맞춰 받는다.
	d := pg_get_functiondef('public.scores_guard()'::regprocedure);
	if position('week_prev(cur)' in d) = 0 then
		d := replace(d, 'if new.week_id <> -1 and new.week_id not between cur - 1 and cur then',
			'if new.week_id <> -1 then new.week_id := public.week_period(new.week_id); end if;
	if new.week_id <> -1 and new.week_id not between public.week_prev(cur) and cur then');
		execute d;
	end if;
end
$do$;

-- 3) 정산 cron — 매주 월요일 00:05~ KST 에 돌되, 기간이 막 끝난 주에만 지난 기간을 정산한다 -------------
--    (어제(일요일)의 기간 번호 <> 오늘의 기간 번호 일 때). 트로피 한 등급 내리기도 정산과 함께 2주마다.
select cron.unschedule('cattris-weekly-settle') where exists (select 1 from cron.job where jobname = 'cattris-weekly-settle');
select cron.schedule('cattris-weekly-settle', '5 15 * * 0',
	$$ select public.settle_week(public.week_id(now() - interval '1 day')) where public.week_id(now() - interval '1 day') <> public.week_id() $$);

select cron.unschedule('cattris-weekly-history') where exists (select 1 from cron.job where jobname = 'cattris-weekly-history');
select cron.schedule('cattris-weekly-history', '10 15 * * 0',
	$$ select public.record_week_ranks(public.week_id(now() - interval '1 day')) where public.week_id(now() - interval '1 day') <> public.week_id() $$);

select cron.unschedule('cattris-battle-weekly-settle') where exists (select 1 from cron.job where jobname = 'cattris-battle-weekly-settle');
select cron.schedule('cattris-battle-weekly-settle', '6 15 * * 0',
	$$ do $b$ declare pw int := public.week_id(now() - interval '1 day'); begin
		if pw <> public.week_id() then
			perform public.battle_settle_week(pw);
			perform public.battle_week_drop(public.week_id());
		end if;
	end $b$ $$);

-- 확인: 12/14~12/27 = 2971, 12/28 = 2973
select public.week_id() now_w, public.week_id('2026-12-21 00:00:00+09') w1221, public.week_id('2026-12-28 00:00:00+09') w1228,
	public.week_prev(2973) p2973, public.week_prev(2971) p2971, public.week_end_at(2971) end2971, public.week_end_at(2970) end2970,
	(select count(*) from cron.job where command like '%week_id(now() - interval%') new_crons;
