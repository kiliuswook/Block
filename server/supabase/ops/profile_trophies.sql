-- Cat-Tris: 프로필 · 업적 트로피 · 주간 랭킹 역대 기록 (2026-12-08)
-- docs/systems/profile.md. 운영 프로젝트 cattris 의 SQL Editor 에 통째로 붙여 Run 한다.
-- 한 트랜잭션이라 실패하면 아무것도 바뀌지 않는다. 여러 번 실행해도 안전하다.
-- 같은 내용이 schema.sql 끝 "프로필" 절에도 있다(새 프로젝트를 만들 때용).
--
-- 하는 일
--  1) profiles 표: 내 이름 · 대표 냥이 · 레벨 · 걸어 둔 업적 트로피 3개 · 얻은 트로피 (앱이 세이브 백업 뒤 upsert)
--  2) week_ranks 표: 끝난 주마다 모드별 모든 참가자의 최종 순위 · 기록 · 참가자 수 (지우지 않는다)
--  3) record_week_ranks(w): 그 주를 week_ranks 에 적는다. 매주 정산 cron 바로 뒤에 돈다
--  4) 지금 남아 있는 지난 주간 행(최근 8주)으로 week_ranks 를 한 번 채운다
--  5) get_profile(user): 프로필 + 주간 랭킹 기록(최근 40줄)을 JSON 하나로
-- 신뢰 모델은 A안 그대로(지갑·업적의 주인은 클라이언트) — 트로피 목록은 앱이 보낸 값을 믿는다.

begin;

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

-- 4) 지금 남아 있는 지난 주들(최근 8주)을 한 번 채운다.
select public.record_week_ranks(w)
from (select distinct week_id as w from public.scores
	where week_id >= 0 and week_id < public.week_id()) weeks;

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

commit;

-- 확인: 채운 주 수와 행 수, 함수가 도는지
select count(distinct week_id) as weeks, count(*) as rows from public.week_ranks;
select jobname, schedule from cron.job where jobname like 'cattris-weekly%';
