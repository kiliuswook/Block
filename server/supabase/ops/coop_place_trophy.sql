-- 협동 트로피를 판 순위별로 (2026-12-09 원더 "부활 2번 · 완전히 쓰러지면 마지막 순위 · 마지막 1명이 남으면 끝 ·
-- 순위별 트로피 보상"). multi_rank.sql 의 coop_delta 만 바꾼다 — 대전 battle_delta 와 같은 식(AI 동료 셋).
-- 앱 coop_rules.gd trophy_delta() 와 같아야 한다. 지우는 것 없음. 다시 돌려도 된다.
-- 2) 협동 한 판 트로피 증감 — coop_rules.gd trophy_delta() 와 같은 식 (2026-12-09 원더 "순위별 트로피 보상":
--    판 순위(탈락 순서)로 대전과 같은 battle_delta 를 쓴다. 1단계 동료는 모두 AI 라 opp = 내 트로피 AI 셋.
--    f(층수)는 더 쓰지 않는다 — coop_submit 의 인자를 바꾸지 않으려고 남겨 둔다.)
create or replace function public.coop_delta(mine int, f int, p_place int)
returns int language sql immutable as $$
	select public.battle_delta(coalesce(mine, 1000), greatest(1, least(4, coalesce(p_place, 4))),
		array[coalesce(mine, 1000), coalesce(mine, 1000), coalesce(mine, 1000)], array[true, true, true]);
$$;

-- 확인: 1000 트로피 1위 +15 · 4위 -6(브론즈 절반) · 1600 2위 +5
select public.coop_delta(1000, 0, 1) as d_1000_p1, public.coop_delta(1000, 0, 4) as d_1000_p4,
	public.coop_delta(1600, 0, 2) as d_1600_p2, public.coop_delta(1600, 0, 4) as d_1600_p4;
