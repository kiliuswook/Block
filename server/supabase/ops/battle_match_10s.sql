-- 대전 매칭: 10초 안에 네 명이 안 차면 잡힌 사람 + AI 로 시작 (2026-12-09 원더, 예전 20초)
-- schema.sql 의 battle_queue_poll 과 같다 — 함수만 바꾼다 (표·행은 그대로).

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
