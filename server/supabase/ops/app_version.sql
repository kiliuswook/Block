-- 앱 업데이트 알림·강제 (2026-12-18, docs/systems/app_update.md) — 운영 서버(cattris)에 SQL Editor 로 실행.
-- 여러 번 돌려도 안전하다(값은 처음 한 번만 넣는다). admin_tool.sql 뒤에 돌린다(adm_guard·adm_log 를 쓴다).
--
-- 흐름: 앱이 로비에 들어올 때 get_app_version('android'|'ios') 를 부른다(로그인 없이도 된다).
--   지금 버전 < min_version    → 강제 창(닫기 없음, [업데이트]만)
--   지금 버전 < latest_version → 알림 창([나중에]·[업데이트], 앱을 켤 때 한 번)
-- iOS 는 앱이 App Store 조회(itunes lookup)로 실제 판매 중인 버전을 직접 읽어 latest 로 쓴다 → 서버 값을 안 고쳐도 된다.
-- 안드로이드는 플레이 공개 조회 방법이 없어 프로덕션 출시가 끝나면 latest_version 을 올린다(store_release.md 출시 순서).

create table if not exists public.app_version (
	platform text primary key check (platform in ('android', 'ios')),
	latest_version text not null default '',
	min_version text not null default '',
	store_url text not null default '',
	note text not null default '',
	updated_at timestamptz not null default now()
);
alter table public.app_version enable row level security;  -- 정책 없음 = 함수로만

insert into public.app_version (platform, latest_version, min_version, store_url, note) values
	('android', '1.0.1', '', 'https://play.google.com/store/apps/details?id=com.wonderwheel.cattris', '첫 값 2026-12-18'),
	('ios', '', '', 'itms-apps://apps.apple.com/app/id6843327708', '첫 값 2026-12-18 — latest 는 앱이 App Store 에서 읽는다')
on conflict (platform) do nothing;

-- 버전 글자 모양: 빈 값 또는 1~4 마디 숫자(1.0.1).
create or replace function public.app_version_ok(v text)
returns boolean language sql immutable as $$
	select coalesce(v, '') = '' or v ~ '^[0-9]{1,4}(\.[0-9]{1,4}){0,3}$';
$$;

-- 앱이 부른다 (anon 도 된다).
create or replace function public.get_app_version(p_platform text)
returns json language sql stable security definer set search_path = public as $$
	select coalesce((
		select json_build_object('latest', latest_version, 'min', min_version, 'url', store_url)
		from public.app_version where platform = p_platform
	), '{}'::json);
$$;
revoke all on function public.get_app_version(text) from public;
grant execute on function public.get_app_version(text) to anon, authenticated;

-- 운영툴 (admin_tool.sql 의 adm_guard 로 잠금) ---------------------------------------------------
create or replace function public.adm_app_versions()
returns json language plpgsql stable security definer set search_path = public as $$
begin
	perform public.adm_guard();
	return coalesce((select json_agg(row_to_json(a) order by a.platform) from public.app_version a), '[]'::json);
end $$;

create or replace function public.adm_set_app_version(p_platform text, p_latest text, p_min text,
		p_store_url text default null, p_note text default '')
returns json language plpgsql security definer set search_path = public as $$
declare r public.app_version;
begin
	perform public.adm_guard();
	if p_platform not in ('android', 'ios') then
		raise exception 'bad platform';
	end if;
	if not public.app_version_ok(p_latest) or not public.app_version_ok(p_min) then
		raise exception 'bad version (예: 1.0.2)';
	end if;
	update public.app_version set
		latest_version = coalesce(p_latest, ''),
		min_version = coalesce(p_min, ''),
		store_url = coalesce(nullif(p_store_url, ''), store_url),
		note = coalesce(p_note, ''),
		updated_at = now()
	where platform = p_platform
	returning * into r;
	perform public.adm_log('app_version', p_platform,
		jsonb_build_object('latest', r.latest_version, 'min', r.min_version, 'note', r.note));
	return row_to_json(r);
end $$;
-- Supabase 기본 권한이 anon 에도 실행을 열어 둔다 — 운영 함수는 anon 에서 닫는다(adm_guard 가 막지만 한 겹 더).
revoke all on function public.adm_app_versions() from public, anon;
revoke all on function public.adm_set_app_version(text, text, text, text, text) from public, anon;
grant execute on function public.adm_app_versions() to authenticated;
grant execute on function public.adm_set_app_version(text, text, text, text, text) to authenticated;
