-- 멀티(서바이벌) 주간 보상 뒤 트로피 한 등급 내리기 (2026-12-14, 원더 승인 — "멀티 보상이후 점수 초기화" 추천안).
-- docs/systems/battle.md 4.2절. 기기 쪽 같은 식: mobile/battle/battle_rules.gd week_drop() · battle_reward.gd roll_week().
--   · 주가 바뀌면(월 00:06 KST cron) 지난주 정산(battle_settle_week — 순위는 그 주 판 기록의 트로피로 줄 세우므로
--     이 내리기와 상관없다) 뒤에 모든 계정의 battle_trophies.trophy 를 바로 아래 등급 시작점으로 내린다:
--       신(2400~) → 2000 · 초인(2000~) → 1600 · 고수(1600~) → 1200 · 중수(1200~) → 1000(평민 시작점 = 첫 트로피) · 평민 그대로.
--     결과가 지금보다 높아지는 일은 없다(각 구간의 결과가 그 구간 시작보다 낮다). 최고 기록(best)은 그대로.
--   · 그 주를 쉰 계정도 똑같이 한 번 내린다(제안값). 내리는 폭은 한 등급(제안값).
--   · 한 주에 한 번만: battle_trophies.drop_week = 내린 주. cron 이 두 번 돌아도 두 번 내리지 않는다.
--   · 내린 계정마다 기록(battle_week_drop) + 안내 우편(제목 '새 주 트로피 조정', 보낸 이 '트로피 등급', 첨부 없음, 7일).
--     앱(mobile/mail/mail_box.gd)은 이 제목·보낸 이를 보고 본문 끝 "(전 → 후)" 를 번역 문구로 바꿔 보인다.
-- 이 파일은 기존 점수를 지금 바꾸지 않는다 — 함수와 cron 만 만든다. 첫 내리기는 다음 주 cron 때.
-- 실행: Supabase 대시보드 → cattris → SQL Editor 에 통째로 붙여 Run. 몇 번 실행해도 같다. 확인: 맨 아래 쿼리.

begin;

alter table public.battle_trophies add column if not exists drop_week int not null default -1;

create table if not exists public.battle_week_drop (
	user_id    uuid not null references auth.users(id) on delete cascade,
	week_id    int  not null,
	before     int  not null,
	after      int  not null,
	created_at timestamptz not null default now(),
	primary key (user_id, week_id)
);
alter table public.battle_week_drop enable row level security;
-- 정책 없음 = 앱은 못 읽는다(운영툴 adm_* · SQL Editor 로만).

-- 한 등급 내린 값 (battle_rules.gd week_drop 과 같은 식).
create or replace function public.battle_week_drop_to(t int)
returns int language sql immutable as $$
	select case
		when t >= 2400 then 2000
		when t >= 2000 then 1600
		when t >= 1600 then 1200
		when t >= 1200 then 1000
		else t end;
$$;

create or replace function public.battle_tier_name(t int)
returns text language sql immutable as $$
	select case
		when t >= 2400 then '신'
		when t >= 2000 then '초인'
		when t >= 1600 then '고수'
		when t >= 1200 then '중수'
		else '평민' end;
$$;

-- w = 막 시작한 주(week_id()). 내린 계정 수를 돌려준다.
create or replace function public.battle_week_drop(w int)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
	with cand as (
		select bt.user_id, bt.trophy as before, public.battle_week_drop_to(bt.trophy) as after
		from public.battle_trophies bt
		where bt.drop_week < w and public.battle_week_drop_to(bt.trophy) < bt.trophy
		for update
	), upd as (
		update public.battle_trophies bt set trophy = c.after, drop_week = w
		from cand c where bt.user_id = c.user_id
		returning bt.user_id
	), logged as (
		insert into public.battle_week_drop (user_id, week_id, before, after)
		select c.user_id, w, c.before, c.after from cand c
		on conflict (user_id, week_id) do nothing
		returning user_id, before, after
	)
	insert into public.mail (user_id, title, body, sender, attach, expires_at)
	select l.user_id, '새 주 트로피 조정',
		format('새 주가 시작돼 트로피가 %s 시작점 %s(으)로 조정됐어요. (%s → %s)',
			public.battle_tier_name(l.after), l.after, l.before, l.after),
		'트로피 등급', '{}'::jsonb, now() + interval '7 days'
	from logged l;
	get diagnostics n = row_count;
	return n;
end $$;

revoke execute on function public.battle_week_drop(int) from public, anon, authenticated;
revoke execute on function public.battle_week_drop_to(int) from public, anon;
revoke execute on function public.battle_tier_name(int) from public, anon;

-- 주간 정산 cron 하나에 이어 붙인다: 정산(보상) 먼저, 그다음 내리기.
select cron.unschedule('cattris-battle-weekly-settle')
	where exists (select 1 from cron.job where jobname = 'cattris-battle-weekly-settle');
select cron.schedule('cattris-battle-weekly-settle', '6 15 * * 0',
	$$ select public.battle_settle_week(public.week_id() - 1); select public.battle_week_drop(public.week_id()); $$);

commit;

-- 확인 (값을 바꾸지 않는다)
select (select command from cron.job where jobname = 'cattris-battle-weekly-settle') as cron_cmd,
	public.battle_week_drop_to(2600) as god, public.battle_week_drop_to(2100) as super,
	public.battle_week_drop_to(1700) as master, public.battle_week_drop_to(1250) as adept,
	public.battle_week_drop_to(1100) as commoner,
	(select count(*) from public.battle_trophies where public.battle_week_drop_to(trophy) < trophy) as would_drop_now;
