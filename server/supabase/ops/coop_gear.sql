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
