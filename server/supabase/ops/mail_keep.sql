-- 받은 우편도 기간 끝까지 남기기 (2026-12-15, docs/systems/mail.md 2절) — schema.sql 의 mail_list_kept() 와 같은 내용.
-- 원더 "우편은 받으면 바로 사라지지 않게 남겨줘. 보관기간이 끝나면 사라져도 좋아( 30일? )".
-- 새 함수 하나만 더한다(표·데이터·mail_list()·mail_claim() 은 그대로). 받기(mail_claim)는 그대로라 받은 우편을 다시 받을 수 없다.
-- 3-1) 받은 것까지 든 우편 목록 (2026-12-15, 새 앱이 부른다 — 옛 앱 0.1.0 (19)까지는 위 mail_list() 그대로) --------
-- [{id, kind: 'admin'|'rank', title, body, sender, attach, sent, left, mode, week, rank, claimed}]
-- 안 받은 것 먼저(최근 것부터), 그 뒤 받은 것(최근 것부터), 합쳐 100통까지.
-- 2026-12-15 원더 "우편은 받으면 바로 사라지지 않게 남겨줘. 보관기간이 끝나면 사라져도 좋아": 받은 우편도
-- 기간(expires_at · 랭킹 보상은 주 끝 + 30일)이 끝날 때까지 claimed = true 로 돌려준다(ops/mail_keep.sql). 옛 앱은 claimed 를 몰라 받은 우편을 다시 [받기]로 세므로 함수를 따로 둔다.
-- sent = 보낸 시각(유닉스 초), left = 남은 초(서버 시계 — 기기 시간과 무관).
create or replace function public.mail_list_kept()
returns json language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); joined timestamptz; out json;
begin
	if me is null then
		return '[]'::json;
	end if;
	select created_at into joined from auth.users where id = me;
	with m as (
		select 'm' || x.id as id, 'admin' as kind, x.title, x.body, x.sender, x.attach,
			x.created_at as sent_at, x.expires_at as exp_at, null::text as mode, null::int as week, null::int as rnk,
			exists (select 1 from public.mail_box b where b.mail_id = x.id and b.user_id = me) as got
		from public.mail x
		where (x.user_id = me or (x.user_id is null and (x.new_users or x.created_at >= joined)))
			and x.expires_at > now()
		union all
		select 'r' || r.week_id || '_' || r.mode, 'rank', '', '', '', public.mail_reward_attach(r),
			public.week_end_at(r.week_id),
			public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()),
			r.mode, r.week_id, r.rank, r.claimed_at is not null
		from public.rewards r
		where r.user_id = me
			and public.week_end_at(r.week_id) + make_interval(days => public.mail_reward_days()) > now()
	)
	select coalesce(json_agg(json_build_object(
			'id', id, 'kind', kind, 'title', title, 'body', body, 'sender', sender, 'attach', attach,
			'sent', extract(epoch from sent_at)::bigint,
			'left', greatest(0, extract(epoch from exp_at - now())::bigint),
			'mode', mode, 'week', week, 'rank', rnk, 'claimed', got) order by got, sent_at desc), '[]'::json)
		into out
	from (select * from m order by got, sent_at desc limit 100) t;
	return out;
end $$;

revoke execute on function public.mail_list_kept() from public, anon;
grant execute on function public.mail_list_kept() to authenticated;
