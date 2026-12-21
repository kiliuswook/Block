-- 서바이벌 비공개 방 · 친구 초대 (2026-12-21 원더 결정 카드 "친구 초대 만들고 멀티 등록") — docs/systems/coop.md 6.7절,
-- docs/systems/crazygames.md 14절. ops/coop_room.sql · ops/coop_gear.sql 뒤에 돌린다(그 tick · view · enter · reopen 을 덮어쓴다).
--
-- 무엇을 더하나
--   - coop_rooms 에 열 둘: private(기본 false = 공개) · code(비공개 방 코드 6자, 공개 방은 null).
--     기본값이 공개라 지금 앱(플레이 1.0.4 이하 · iOS)과 공개 매칭은 그대로 돈다.
--   - 공개 매칭(coop_room_enter)은 비공개 방을 잡지 않는다.
--   - 비공개 방은 10초 뒤 AI 로 채우지 않는다. 방장(가장 앞 자리)이 coop_room_start 를 부를 때 빈자리를 AI 로 채우고
--     5초 뒤 시작한다(fill_at 이 'infinity' 였다가 start 가 지금으로 당긴다). 판이 끝나면 같은 방에서 다시 방장 시작을 기다린다.
--   - 새 함수 셋: coop_room_private(방 만들기) · coop_room_join(코드로 들어가기) · coop_room_start(방장 시작).
--   - 판 중(play)인 방에도 코드로 들어갈 수 있다 — 대기 화면에서 그 판이 끝나기를 기다렸다가 다음 판에 같이 한다.
--     시작 직전(count)에 누가 들어오면 카운트를 멈추고 다시 방장 시작을 기다린다.
--   - 비공개 방 판은 battle_matches.kind = 'coop_friend' 로 만든다. 트로피(coop_submit)는 kind = 'coop' 판만 세므로
--     친구끼리 판은 트로피가 오르내리지 않는다(친구끼리 등수를 몰아주는 농사 막기). 연결 신호(battle_signal_*)는 kind 를 안 본다.
--   - coop_room_view 에 'private' · 'code' · 'host'(방장 자리) 가 붙는다. 예전 앱은 모르는 키를 무시한다.
-- 지우거나 바꾸는 데이터 없음(열 추가 · 함수 교체만). 여러 번 돌려도 된다.
-- 실행: Supabase cattris → SQL Editor 에 통째로 붙여 Run. 확인 · 되돌리기: 맨 아래.

alter table public.coop_rooms add column if not exists private boolean not null default false;
alter table public.coop_rooms add column if not exists code text;
create unique index if not exists coop_rooms_code on public.coop_rooms (code) where code is not null;

-- 방을 다시 기다림으로 — 공개 방은 봇 채우는 10초를 처음부터, 비공개 방은 방장 시작을 다시 기다린다
create or replace function public.coop_room_reopen(p_room uuid, t timestamptz)
returns void language sql security definer set search_path = public as $$
	update public.coop_rooms set state = 'open',
		fill_at = case when private then 'infinity'::timestamptz else t + interval '10 seconds' end,
		start_at = null, seed = null, ai = '{}'
	where id = p_room and state in ('open', 'count');
$$;

-- 방 상태 넘기기 (open → count → play → open). coop_gear.sql 판 + 비공개 갈래.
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
			update public.coop_rooms set state = 'open',
				fill_at = case when ro.private then 'infinity'::timestamptz else t + interval '10 seconds' end,
				start_at = null, seed = null, ai = '{}', match_id = null
			where id = p_room;
		end if;
	elsif ro.state = 'open' then
		-- 공개: 네 명이 차거나 10초. 비공개: 방장이 시작을 눌러 fill_at 이 지금이 됐을 때만.
		if (n >= 4 and not ro.private) or t >= ro.fill_at then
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
			values (ro.seed, ids, ro.ai, nms, cts, trs, grs,
				case when ro.private then 'coop_friend' else 'coop' end)
			returning id into mid;
		update public.coop_rooms set state = 'play', match_id = mid, games = games + 1 where id = p_room;
		update public.coop_room_members set in_game = true, seen_at = t where room_id = p_room;
	end if;
end $$;

-- 앱이 보는 방 모양 (coop_gear.sql 판 + private · code · host)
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
		'fill_in', case when ro.fill_at = 'infinity'::timestamptz then null
			else greatest(0, extract(epoch from ro.fill_at - t)) end,
		'start_in', case when ro.start_at is null then null else greatest(0, extract(epoch from ro.start_at - t)) end,
		'seed', ro.seed, 'ai', to_jsonb(ro.ai),
		'private', ro.private, 'code', ro.code,
		'host', (select min(m.seat) from public.coop_room_members m where m.room_id = p_room),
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

-- 공개 매칭 — coop_gear.sql 판에서 "비공개 방은 잡지 않는다" 한 줄만 더했다. 이미 방에 있으면(비공개 방 포함) 그 방으로 돌아온다.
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
		where ro.state = 'open' and ro.ver = coalesce(p_ver, 0) and not ro.private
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

-- 지금 든 방에서 빠진다 (방 만들기 · 다른 방 코드로 들어가기 전에). 잠금은 부르는 쪽이 잡는다.
create or replace function public.coop_room_quit_current(me uuid, t timestamptz)
returns void language plpgsql security definer set search_path = public as $$
declare rid uuid;
begin
	delete from public.coop_room_members where user_id = me returning room_id into rid;
	if rid is not null then
		perform public.coop_room_reopen(rid, t);
		delete from public.coop_rooms ro
			where ro.id = rid and not exists (select 1 from public.coop_room_members m where m.room_id = ro.id);
	end if;
end $$;

-- 비공개 방 만들기 → 방 모양(code 포함). 지금 다른 방에 있으면 빠지고 만든다.
create or replace function public.coop_room_private(p_name text, p_cat text, p_ver int, p_gear text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	tr  int;
	rid uuid;
	c   text;
	abc text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';  -- 헷갈리는 I L O 0 1 은 뺐다
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	perform public.coop_room_sweep(t);
	perform public.coop_room_quit_current(auth.uid(), t);
	loop
		c := '';
		for k in 1 .. 6 loop
			c := c || substr(abc, 1 + floor(random() * length(abc))::int, 1);
		end loop;
		exit when not exists (select 1 from public.coop_rooms ro where ro.code = c);
	end loop;
	select bt.trophy into tr from public.battle_trophies bt where bt.user_id = auth.uid();
	insert into public.coop_rooms (ver, fill_at, private, code)
		values (coalesce(p_ver, 0), 'infinity'::timestamptz, true, c) returning id into rid;
	insert into public.coop_room_members (user_id, room_id, seat, name, cat, gear, trophy, seen_at)
		values (auth.uid(), rid, 0, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32),
			left(coalesce(p_gear, ''), 16), coalesce(tr, 1000), t);
	return public.coop_room_view(rid, auth.uid(), t);
end $$;

-- 코드로 들어가기 → 방 모양 · 못 들어가면 {"error": "not_found" | "version" | "full"}.
-- 이미 그 방에 있으면 돌아온 것으로 친다(판을 마치고 돌아올 때 · 새로고침).
create or replace function public.coop_room_join(p_code text, p_name text, p_cat text, p_ver int, p_gear text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	tr  int;
	ro  public.coop_rooms;
	cur uuid;
	n   int;
	st  int;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	perform public.coop_room_sweep(t);
	select * into ro from public.coop_rooms r where r.code = upper(trim(coalesce(p_code, ''))) and r.private;
	if not found then
		return jsonb_build_object('error', 'not_found');
	end if;
	if ro.ver <> coalesce(p_ver, 0) then
		return jsonb_build_object('error', 'version');
	end if;
	select bt.trophy into tr from public.battle_trophies bt where bt.user_id = auth.uid();
	select m.room_id into cur from public.coop_room_members m where m.user_id = auth.uid();
	if cur = ro.id then
		update public.coop_room_members set name = left(coalesce(p_name, ''), 24), cat = left(coalesce(p_cat, ''), 32),
			gear = left(coalesce(p_gear, ''), 16), trophy = coalesce(tr, trophy), in_game = false, seen_at = t
		where user_id = auth.uid();
	else
		select count(*) into n from public.coop_room_members m where m.room_id = ro.id;
		if n >= 4 then
			return jsonb_build_object('error', 'full');
		end if;
		if cur is not null then
			perform public.coop_room_quit_current(auth.uid(), t);
		end if;
		select min(s) into st from generate_series(0, 3) s
			where not exists (select 1 from public.coop_room_members m where m.room_id = ro.id and m.seat = s);
		insert into public.coop_room_members (user_id, room_id, seat, name, cat, gear, trophy, seen_at)
			values (auth.uid(), ro.id, st, left(coalesce(p_name, ''), 24), left(coalesce(p_cat, ''), 32),
				left(coalesce(p_gear, ''), 16), coalesce(tr, 1000), t);
		-- 시작 직전이면 카운트를 멈추고 방장 시작을 다시 기다린다(새 사람이 판에 같이 들어가게)
		perform public.coop_room_reopen(ro.id, t);
	end if;
	perform public.coop_room_tick(ro.id, t);
	return public.coop_room_view(ro.id, auth.uid(), t);
end $$;

-- 방장 시작 — 비공개 방의 가장 앞 자리 사람만. 빈자리를 AI 로 채우고 5초 뒤 시작. → 방 모양 · 아니면 {"error": ...}
create or replace function public.coop_room_start()
returns jsonb language plpgsql security definer set search_path = public as $$
declare
	t   timestamptz := clock_timestamp();
	rid uuid;
	st  int;
	ro  public.coop_rooms;
begin
	if auth.uid() is null then
		raise exception 'not signed in';
	end if;
	perform pg_advisory_xact_lock(hashtext('cattris_coop_room'));
	select m.room_id, m.seat into rid, st from public.coop_room_members m where m.user_id = auth.uid();
	if rid is null then
		return jsonb_build_object('error', 'gone');
	end if;
	select * into ro from public.coop_rooms where id = rid;
	if not ro.private then
		return jsonb_build_object('error', 'public');
	end if;
	if st <> (select min(m.seat) from public.coop_room_members m where m.room_id = rid) then
		return jsonb_build_object('error', 'not_host');
	end if;
	update public.coop_room_members set seen_at = t where user_id = auth.uid();
	if ro.state = 'open' then
		update public.coop_rooms set fill_at = t where id = rid;
	end if;
	perform public.coop_room_tick(rid, t);
	return public.coop_room_view(rid, auth.uid(), t);
end $$;

revoke execute on function public.coop_room_reopen(uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.coop_room_tick(uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.coop_room_view(uuid, uuid, timestamptz) from public, anon, authenticated;
revoke execute on function public.coop_room_quit_current(uuid, timestamptz) from public, anon, authenticated;
do $$
declare f text;
begin
	foreach f in array array['coop_room_enter(text, text, int, text)', 'coop_room_private(text, text, int, text)',
			'coop_room_join(text, text, text, int, text)', 'coop_room_start()'] loop
		execute format('revoke execute on function public.%s from public, anon', f);
		execute format('grant execute on function public.%s to authenticated', f);
	end loop;
end $$;

notify pgrst, 'reload schema';

-- ── 실행 전 확인 (지금 모양) ─────────────────────────────────────────────────────────────
-- select column_name from information_schema.columns where table_name = 'coop_rooms' order by ordinal_position;
--   → id ver state fill_at start_at seed ai match_id games created_at (10줄, private · code 없음)
-- select proname, pg_get_function_identity_arguments(oid) from pg_proc where proname like 'coop_room_%' order by 1;
--   → enter(… p_gear text) · leave · poll · reopen · sweep · tick · view (7줄)
-- select state, count(*) from public.coop_rooms group by 1;      -- 지금 열린 방 수(돌린 뒤와 같아야 한다)
--
-- ── 실행 후 확인 ─────────────────────────────────────────────────────────────────────────
-- select column_name, column_default from information_schema.columns
--   where table_name = 'coop_rooms' and column_name in ('private', 'code');   → private false · code null (2줄)
-- select count(*) from public.coop_rooms where private;                         → 0 (기존 방은 모두 공개)
-- select proname from pg_proc where proname like 'coop_room_%' order by 1;
--   → enter join leave poll private quit_current reopen start sweep tick view (11줄)
-- 앱에서 서바이벌 매칭이 예전처럼 10초 뒤 AI 로 시작하는지 한 판.
--
-- ── 되돌리기 ─────────────────────────────────────────────────────────────────────────────
-- 1) ops/coop_room.sql 의 coop_room_reopen 한 덩이, ops/coop_gear.sql 의 coop_room_tick · coop_room_view · coop_room_enter
--    세 덩이(맨 아래 revoke/grant 포함)를 다시 Run — 함수가 예전 모양으로 돌아간다.
-- 2) drop function if exists public.coop_room_private(text, text, int, text), public.coop_room_join(text, text, text, int, text),
--      public.coop_room_start(), public.coop_room_quit_current(uuid, timestamptz);
-- 3) (선택) 비공개 방을 비운 뒤 열 지우기:
--    delete from public.coop_rooms where private;   -- 멤버는 on delete cascade
--    drop index if exists public.coop_rooms_code; alter table public.coop_rooms drop column if exists code, drop column if exists private;
--    열을 남겨 두어도 예전 함수는 모르는 열이라 영향이 없다.
