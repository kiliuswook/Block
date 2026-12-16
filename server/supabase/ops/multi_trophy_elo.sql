-- 멀티(서바이벌·대전) 트로피에 상대 트로피를 반영 (2026-12-16 원더 "1,2,3,4등 고정 점수 차감이 아닌 매칭된 유저의
-- 점수를 영향으로 · 낮은 유저가 높은 유저와 하면 져도 덜 깎이고 이기면 많이 오름 · 반대도 · 비슷하면 지금 밸런스").
-- docs/systems/battle.md 4절. 앱 battle_rules.gd trophy_delta() 와 같은 식이어야 한다.
--
--   e      = 상대들과의 평균 기대 승률. 사람 상대 = 1 / (1 + 10^((상대 − 나) / 800)), AI 상대 = 0.5(트로피를 보지 않는다)
--   증감   = (이긴 몫[순위] × clamp(2(1−e), 0.2, 1.8) − 진 몫[순위] × clamp(2e, 0.2, 1.8)) × AI 몫 평균(사람 1 · AI 0.5)
--   이긴 몫 = 15 · 10 · 5 · 0, 진 몫 = 0 · 5 · 10 · 12.5 (1~4위) → 같은 점수면 +15 · +5 · −5 · −13
--   (2026-12-16 2차 원더 "점수 변동량이 너무 커. 반으로 줄이자 +,- 모두 반값으로" — 처음 값 30·20·10·0 / 0·10·20·25 의 절반)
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

-- 확인: 같은 점수 1500 → 15 · 5 · −5 · −13 / 1000 vs 1400 셋 → 23 · 13 · 3 · −3 / 1400 vs 1000 셋 → 7 · −3 · −13 · −19
--       2400 vs 1200 셋 → 3 · −23(1·4위) / AI 셋 1000 → 8 · −3 / submit 인자
select
	(select array_agg(public.battle_delta(1500, r, array[1500, 1500, 1500], array[false, false, false]) order by r)
		from generate_series(1, 4) r) as eq_1500,
	(select array_agg(public.battle_delta(1000, r, array[1400, 1400, 1400], array[false, false, false]) order by r)
		from generate_series(1, 4) r) as low_1000_vs_1400,
	(select array_agg(public.battle_delta(1400, r, array[1000, 1000, 1000], array[false, false, false]) order by r)
		from generate_series(1, 4) r) as high_1400_vs_1000,
	public.battle_delta(2400, 1, array[1200, 1200, 1200], array[false, false, false]) as d_2400_p1,
	public.battle_delta(2400, 4, array[1200, 1200, 1200], array[false, false, false]) as d_2400_p4,
	public.coop_delta(1000, 0, 1) as ai_1000_p1, public.coop_delta(1000, 0, 4) as ai_1000_p4,
	(select string_agg(pg_get_function_identity_arguments(oid), ' | ') from pg_proc where proname = 'coop_submit')
		as submit_args;
