-- 2주 단위 운영 (2026-12-14 원더: "모든 로테이션은 2주 단위로 진행. 멀티 순위 보상도 2주단위.")
-- 2026-12-21(월, 주 번호 2972)부터 week_id() 는 **2주 기간의 첫 주 번호**(2972, 2974, …)를 돌려준다.
-- 클라이언트 core/scripts/service_plan.gd (START_WEEK·PERIOD_WEEKS) 와 같은 값이어야 한다. 명세 docs/systems/service_plan.md.
-- 그 전 주는 예전과 같다 — 지금 실행해도 12/20 까지는 아무것도 바뀌지 않는다. 여러 번 실행해도 된다.

-- 1) 주 번호 -----------------------------------------------------------------------------------------
create or replace function public.week_raw(ts timestamptz default now())
returns int language sql stable as $$
  select ((extract(epoch from ts)::bigint - 313200) / 604800)::int;
$$;

create or replace function public.week_period(w int)
returns int language sql immutable as $$
  select case when w < 2972 then w else w - ((w - 2972) % 2) end;
$$;

-- 바로 앞 기간 (2972 → 2971, 2974 → 2972)
create or replace function public.week_prev(w int)
returns int language sql immutable as $$
  select case when public.week_period(w) <= 2972 then public.week_period(w) - 1 else public.week_period(w) - 2 end;
$$;

create or replace function public.week_id(ts timestamptz default now())
returns int language sql stable as $$
  select public.week_period(public.week_raw(ts));
$$;

-- 기간이 끝나는 시각 (다음 기간 월요일 00:00 KST). 우편 보관 기한·멀티 순위 범위가 쓴다.
create or replace function public.week_end_at(w int)
returns timestamptz language sql immutable as $$
  select to_timestamp(313200 + (public.week_period(w)::bigint + case when w >= 2972 then 2 else 1 end) * 604800);
$$;

-- 2) 기간 범위를 쓰는 함수 고치기 (운영 정의를 그대로 받아 그 줄만 바꾼다) -------------------------------
do $do$
declare d text;
begin
	d := pg_get_functiondef('public.multi_week_last(int)'::regprocedure);
	d := replace(d, 'to_timestamp((w::bigint + 1) * 604800 + 313200)', 'public.week_end_at(w)');
	execute d;

	-- 랭킹 기록: 옛 앱(1주 번호)이 기간 둘째 주 번호를 보내도 기간 번호로 맞춰 받는다.
	d := pg_get_functiondef('public.scores_guard()'::regprocedure);
	if position('week_prev(cur)' in d) = 0 then
		d := replace(d, 'if new.week_id <> -1 and new.week_id not between cur - 1 and cur then',
			'if new.week_id <> -1 then new.week_id := public.week_period(new.week_id); end if;
	if new.week_id <> -1 and new.week_id not between public.week_prev(cur) and cur then');
		execute d;
	end if;
end
$do$;

-- 3) 정산 cron — 매주 월요일 00:05~ KST 에 돌되, 기간이 막 끝난 주에만 지난 기간을 정산한다 -------------
--    (어제(일요일)의 기간 번호 <> 오늘의 기간 번호 일 때). 트로피 한 등급 내리기도 정산과 함께 2주마다.
select cron.unschedule('cattris-weekly-settle') where exists (select 1 from cron.job where jobname = 'cattris-weekly-settle');
select cron.schedule('cattris-weekly-settle', '5 15 * * 0',
	$$ select public.settle_week(public.week_id(now() - interval '1 day')) where public.week_id(now() - interval '1 day') <> public.week_id() $$);

select cron.unschedule('cattris-weekly-history') where exists (select 1 from cron.job where jobname = 'cattris-weekly-history');
select cron.schedule('cattris-weekly-history', '10 15 * * 0',
	$$ select public.record_week_ranks(public.week_id(now() - interval '1 day')) where public.week_id(now() - interval '1 day') <> public.week_id() $$);

select cron.unschedule('cattris-battle-weekly-settle') where exists (select 1 from cron.job where jobname = 'cattris-battle-weekly-settle');
select cron.schedule('cattris-battle-weekly-settle', '6 15 * * 0',
	$$ do $b$ declare pw int := public.week_id(now() - interval '1 day'); begin
		if pw <> public.week_id() then
			perform public.battle_settle_week(pw);
			perform public.battle_week_drop(public.week_id());
		end if;
	end $b$ $$);

-- 확인: 12/14 주 2971 그대로, 12/21~1/3 = 2972, 1/4 = 2974
select public.week_id() now_w,
	public.week_id('2026-12-20 23:59:00+09') w1220, public.week_id('2026-12-21 00:00:00+09') w1221,
	public.week_id('2027-01-03 23:59:00+09') w0103, public.week_id('2027-01-04 00:00:00+09') w0104,
	public.week_prev(2972) p2972, public.week_prev(2974) p2974, public.week_end_at(2972) end2972, public.week_end_at(2971) end2971,
	(select count(*) from cron.job where command like '%week_id(now() - interval%') new_crons;
