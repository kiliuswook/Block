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
-- 2026-12-14: 장비(gear)는 ops/coop_gear.sql 이 덧붙인다 — 이 파일을 다시 돌리면 그 파일도 이어서 돌릴 것.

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
