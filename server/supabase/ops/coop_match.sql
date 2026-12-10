-- 협동 실매칭 (2026-12-10 원더 "협동모드도 멀티플레이로 매칭되어야해") — docs/systems/coop.md 6절.
-- 대전 매칭(battle_queue · battle_queue_poll)과 같은 틀에 줄만 따로 선다. 판 행은 대전과 같은 표
-- battle_matches 에 kind = 'coop' 로 만든다 — 그래서 WebRTC 연결 정보 함수(battle_signal_send/poll)를
-- 그대로 쓴다(그 판 사람만 확인하는 방식이 같다). 결과·트로피는 기존 coop_submit 이 맡는다(판 행은 안 쓴다).
-- 트로피 범위는 보지 않는다(협동은 같이 하는 판이라 실력 차가 덜 중요하다). 4명이 차면 바로,
-- 10초가 지나면 잡힌 사람만으로(혼자여도) 판을 만들고 빈자리는 AI.
-- 같은 내용이 schema.sql 맨 끝 "협동 실매칭" 절에 있다.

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
