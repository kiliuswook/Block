-- 서바이벌 트로피 농사 막기 · 판 id 단위 중복 막기 (2026-12-17 원더 코드리뷰 "모두 진행해줘").
-- docs/systems/coop.md 8절 · battle.md 4.3절. ops/multi_trophy_elo.sql 뒤에 돌린다(그 coop_submit 을 덮어쓴다).
--
-- 고친 것
--   1) 트로피는 "진짜 판" 으로만 오른다. 판 = 서바이벌 판(kind = 'coop') · 내가 그 판 사람 · 6시간 안에 만든 판 ·
--      이 판으로 아직 안 받음. 판이 만들어진 지 20초 안에 낸 결과는 오르지 않는다(내리기만).
--      예전에는 판 id 가 없거나 못 쓰는 판이면 AI 셋(coop_delta)으로 쳐서, 판 없이 45초마다 place=1 로 부르면 +8씩 올랐다.
--   2) 판 id 를 안 보내는 옛 앱(플레이 1.0.0 (21) · iOS 1.0.0 (24)) — 서버가 "내가 든 30분 안의 서바이벌 판 중 아직 안 받은
--      가장 최근 판" 을 찾아 그 판으로 친다. 그런 판이 없으면(혼자 AI 판 · 오프라인 대체 판 · 판 없이 부름) 트로피 0.
--   3) 같은 판 id 를 다시 내면 트로피 0 (예전: AI 셋으로 다시 반영).
--   4) "앞 판과 45초 안이면 0" 규칙은 없앴다 — 판 id 하나에 한 번이라 필요 없고, 빨리 끝난 판과 coop_ledger 가 밀린 결과를
--      연달아 올릴 때 정상 결과가 0 이 됐다.
--   5) 같은 판에서 사람들이 같은 등수를 겹쳐 내면 뒤에 낸 쪽은 그 등수 다음 빈 등수로 내린다(4위가 끝).
--      같은 판 결과는 판마다 잠금(pg_advisory_xact_lock)으로 한 줄씩 처리한다.
-- 돌려주는 값: {"trophy", "delta", "place"(서버가 친 등수), "why"} — why = match(판으로 셈) · used(이미 받은 판) · none(판 없음).
-- 지우는 데이터 없음. 여러 번 돌려도 된다. 실행: Supabase cattris → SQL Editor 에 통째로 붙여 Run. 확인: 맨 아래.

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
