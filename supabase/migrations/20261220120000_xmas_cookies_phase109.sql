-- ════════════════════════════════════════════════════════════════════
--  Phase 109 — 크리스마스 이벤트 기간 · 쿠키(재화) 원장
--  (docs/christmas-2026/PLAN.md)
--
--  · 이벤트 기간은 app_settings 의 세 시각 — 운영 콘솔 › 설정에서 바꾼다. 날짜를 함수에 박지 않는다.
--      xmas_from    꾸미기 · 미션 · 상점이 열리는 시각   (2026-12-22 00:00 KST)
--      xmas_open_at 트리 편지가 공개되는 시각          (2026-12-25 00:00 KST)
--      xmas_until   이벤트 미션 · 배너가 끝나는 시각     (2026-12-31 23:59 KST)
--    학생은 app_settings 를 그대로 읽으므로(settings: read) 앱에도 그대로 간다.
--  · 쿠키 — 결제 없이 이벤트로만 버는 재화. 잔액은 profiles.cookies (본인 행 읽기 정책으로 학생이 바로 본다,
--    update 권한은 주지 않는다), 모든 증감은 private.cookie_ledger 한 줄 + private.cookie_add() 로만.
--      · (user, reason, ref) 유일 — 같은 보상이 두 번 들어오지 않는다 (미션 · 출석 보상이 이것에 기댄다)
--      · 잔액은 0 밑으로 내려가지 않는다 — 모자라면 'not_enough_cookies', 원장 줄도 같이 취소된다
--    학생끼리 쿠키를 주고받는 길은 만들지 않는다 (거래 · 강요 소지).
--  · 운영진: admin_cookies(잔액 + 최근 기록) · admin_grant_cookies(주기/빼기, 기록에 남는다).
--  쿠키를 버는 곳(미션 · 출석 · 가입 선물)과 쓰는 곳(상점)은 Phase 110 · 112 가 붙인다.
--  실DB 는 supabase/migrations/20261220120000_xmas_cookies_phase109.sql 을 실행한다 (여러 번 실행해도 같다).
-- ════════════════════════════════════════════════════════════════════
alter table public.app_settings add column if not exists xmas_from    timestamptz;
alter table public.app_settings add column if not exists xmas_open_at timestamptz;
alter table public.app_settings add column if not exists xmas_until   timestamptz;
update public.app_settings set
  xmas_from    = coalesce(xmas_from,    '2026-12-22 00:00+09'),
  xmas_open_at = coalesce(xmas_open_at, '2026-12-25 00:00+09'),
  xmas_until   = coalesce(xmas_until,   '2026-12-31 23:59+09')
where id;
alter table public.app_settings drop constraint if exists app_settings_xmas_order;
alter table public.app_settings add constraint app_settings_xmas_order check (
  (xmas_from is null or xmas_until is null or xmas_from < xmas_until)
  and (xmas_open_at is null or ((xmas_from is null or xmas_open_at >= xmas_from) and (xmas_until is null or xmas_open_at <= xmas_until))));

-- 운영 콘솔 설정 저장에 이벤트 기간 세 칸 (schema.sql 의 같은 함수와 같다)
create or replace function public.admin_update_settings(p_patch jsonb, p_staff uuid)
returns jsonb language plpgsql security definer set search_path = public, private as $fn$
declare v text := private.require_perm(p_staff, 'any');
begin
  -- 수치 · 배너는 settings, 서비스 열고 닫기(is_open)는 service 또는 settings (Phase 51 표)
  -- 서비스 열고 닫기 · 서버 점검(Phase 52)은 service 또는 settings, 나머지는 settings
  if not private.staff_can(v, 'settings')
     and exists (select 1 from jsonb_object_keys(coalesce(p_patch, '{}'::jsonb)) k
                  where k not in ('is_open', 'maintenance', 'maintenance_msg', 'maintenance_until', 'maintenance_at')) then
    raise exception 'admin_only';
  end if;
  if (p_patch ?| array['is_open', 'maintenance', 'maintenance_msg', 'maintenance_until', 'maintenance_at'])
     and not (private.staff_can(v, 'service') or private.staff_can(v, 'settings')) then
    raise exception 'no_permission';
  end if;
  update public.app_settings set
    is_open               = coalesce((p_patch->>'is_open')::boolean, is_open),
    notice                = coalesce(p_patch->>'notice', notice),
    room_minutes          = coalesce((p_patch->>'room_minutes')::int, room_minutes),
    extend_minutes        = coalesce((p_patch->>'extend_minutes')::int, extend_minutes),
    vote_window_sec       = coalesce((p_patch->>'vote_window_sec')::int, vote_window_sec),
    max_rounds            = coalesce((p_patch->>'max_rounds')::smallint, max_rounds),
    rematch_cooldown_days = coalesce((p_patch->>'rematch_cooldown_days')::int, rematch_cooldown_days),
    auto_suspend_reports  = coalesce((p_patch->>'auto_suspend_reports')::int, auto_suspend_reports),
    max_open_rooms        = coalesce((p_patch->>'max_open_rooms')::int, max_open_rooms),
    -- Phase 19 — AI 검토 · AI 대화 (컬럼은 Phase 19 에서 추가. 이 함수가 먼저 만들어져도 실행 시점엔 있다)
    ai_moderation         = coalesce((p_patch->>'ai_moderation')::boolean, ai_moderation),
    ai_mod_daily_cap      = coalesce((p_patch->>'ai_mod_daily_cap')::int, ai_mod_daily_cap),
    ai_chat               = coalesce((p_patch->>'ai_chat')::boolean, ai_chat),
    ai_chat_per_user      = coalesce((p_patch->>'ai_chat_per_user')::int, ai_chat_per_user),
    ai_chat_daily_cap     = coalesce((p_patch->>'ai_chat_daily_cap')::int, ai_chat_daily_cap),
    ai_chat_minutes       = coalesce((p_patch->>'ai_chat_minutes')::int, ai_chat_minutes),
    ai_chat_max_turns     = coalesce((p_patch->>'ai_chat_max_turns')::int, ai_chat_max_turns),
    -- Phase 44 — 익명편지 잠금 (가입한 학생이 letters_gate_min 명이 될 때까지)
    letters_gate          = coalesce((p_patch->>'letters_gate')::boolean, letters_gate),
    letters_gate_min      = coalesce((p_patch->>'letters_gate_min')::int, letters_gate_min),
    -- Phase 52 — 서버 점검 (끝나는 시각은 빈 값이면 지운다)
    maintenance           = coalesce((p_patch->>'maintenance')::boolean, maintenance),
    maintenance_msg       = coalesce(left(p_patch->>'maintenance_msg', 300), maintenance_msg),
    maintenance_until     = case when p_patch ? 'maintenance_until' then nullif(p_patch->>'maintenance_until', '')::timestamptz else maintenance_until end,
    -- Phase 53 — 점검 예약 (이 시각이 되면 저절로 점검 중. 빈 값이면 예약 취소)
    maintenance_at        = case when p_patch ? 'maintenance_at' then nullif(p_patch->>'maintenance_at', '')::timestamptz else maintenance_at end,
    -- Phase 91 — 동아리 뱃지 출시 (컬럼은 Phase 91 에서 추가. 실행 시점엔 있다)
    club_badges           = coalesce((p_patch->>'club_badges')::boolean, club_badges),
    -- Phase 109 — 크리스마스 이벤트 기간 (컬럼은 Phase 109 에서 추가. 빈 값이면 지운다)
    xmas_from             = case when p_patch ? 'xmas_from' then nullif(p_patch->>'xmas_from', '')::timestamptz else xmas_from end,
    xmas_open_at          = case when p_patch ? 'xmas_open_at' then nullif(p_patch->>'xmas_open_at', '')::timestamptz else xmas_open_at end,
    xmas_until            = case when p_patch ? 'xmas_until' then nullif(p_patch->>'xmas_until', '')::timestamptz else xmas_until end
  where id;
  insert into private.audit_log (staff_id, action, detail) values (p_staff, 'update_settings', p_patch);
  return public.admin_get_settings();
end
$fn$;

-- ── 쿠키 ──
alter table public.profiles add column if not exists cookies int not null default 0;
alter table public.profiles drop constraint if exists profiles_cookies;
alter table public.profiles add constraint profiles_cookies check (cookies >= 0);

create table if not exists private.cookie_ledger (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  delta      int  not null check (delta <> 0),
  reason     text not null check (reason ~ '^[a-z0-9_]{1,40}$'),   -- staff · mission · attend · shop …
  ref        text not null default '' check (char_length(ref) <= 80),
  created_at timestamptz not null default now(),
  unique (user_id, reason, ref)
);
alter table private.cookie_ledger enable row level security;
revoke all on private.cookie_ledger from public, anon, authenticated;

-- 쿠키 더하기 · 빼기 — 증감은 모두 여기로. 같은 (reason, ref) 가 이미 있으면 아무것도 안 하고 false.
create or replace function private.cookie_add(p_user uuid, p_delta int, p_reason text, p_ref text default '')
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  insert into private.cookie_ledger (user_id, delta, reason, ref)
  values (p_user, p_delta, p_reason, coalesce(p_ref, ''))
  on conflict (user_id, reason, ref) do nothing;
  if not found then return false; end if;
  update public.profiles set cookies = cookies + p_delta where id = p_user and cookies + p_delta >= 0;
  if not found then
    if exists (select 1 from public.profiles where id = p_user) then raise exception 'not_enough_cookies'; end if;
    raise exception 'user_not_found';
  end if;
  return true;
end
$fn$;
revoke all on function private.cookie_add(uuid, int, text, text) from public, anon, authenticated;

-- 운영진: 잔액 + 최근 20줄
create or replace function public.admin_cookies(p_staff uuid, p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public, private as $fn$
begin
  perform private.require_staff(p_staff);
  return jsonb_build_object(
    'balance', (select cookies from public.profiles where id = p_user),
    'recent', coalesce((select jsonb_agg(jsonb_build_object('delta', l.delta, 'reason', l.reason, 'at', l.created_at) order by l.id desc)
                          from (select * from private.cookie_ledger where user_id = p_user order by id desc limit 20) l), '[]'::jsonb));
end
$fn$;

-- 운영진: 주기(+) · 빼기(-) — 한 번에 1~10000, 기록에 남는다. 잔액보다 많이 빼면 'not_enough_cookies'
create or replace function public.admin_grant_cookies(p_staff uuid, p_user uuid, p_delta int)
returns int language plpgsql security definer set search_path = public, private as $fn$
begin
  perform private.require_staff(p_staff);
  if p_delta is null or p_delta = 0 or abs(p_delta) > 10000 then raise exception 'bad_count'; end if;
  perform private.cookie_add(p_user, p_delta, 'staff', gen_random_uuid()::text);
  insert into private.audit_log (staff_id, action, target_user, detail)
  values (p_staff, 'grant_cookies', p_user, jsonb_build_object('delta', p_delta));
  return (select cookies from public.profiles where id = p_user);
end
$fn$;

do $do$
declare f text;
begin
  foreach f in array array['admin_cookies(uuid, uuid)', 'admin_grant_cookies(uuid, uuid, int)']
  loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
end
$do$;
notify pgrst, 'reload schema';
