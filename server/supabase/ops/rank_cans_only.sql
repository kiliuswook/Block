-- 2026-12-15 원더 "서바이벌 순위보상에 카드 보상은 제거해줘( 1등 50장.. ) 순위보상은 통조림만 유지."
-- 기간 끝 최종 순위 보상(battle_rank_prize)의 카드를 0으로. 캔은 그대로(1위 20 · 2~3위 15 · 4~10위 10 · 11~30위 6 · 31~50위 3).
-- 이미 정산된 보상(rewards 행·우편)은 그대로 둔다. 다음 정산(2026-12-28 00:06 KST)부터 적용.
-- 판 순위 카드(1위 2장 · 2위 1장)와 기간 끝 등급 카드는 앱이 주므로 바뀌지 않는다.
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
revoke execute on function public.battle_rank_prize(int) from public, anon;

-- 확인: {0,20} {0,15} {0,10} {0,6} {0,3} {0,0}
select public.battle_rank_prize(1) r1, public.battle_rank_prize(3) r3, public.battle_rank_prize(10) r10,
	public.battle_rank_prize(30) r30, public.battle_rank_prize(50) r50, public.battle_rank_prize(51) r51;
