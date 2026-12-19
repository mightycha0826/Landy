-- ════════════════════════════════════════════════════════════════════
--  Phase 118 — 개발자 서버: 서버 점검 중에도 관리자 · 개발자는 그대로 쓴다
--
--  · 주소가 둘 — 본 서버(Worker cnsatinder)와 개발자 서버(Worker cnsatinder-dev, wrangler.jsonc 의 env.dev).
--    DB 는 같다. 개발자 서버에 새 버전을 바로 올려(npx wrangler deploy --env dev) 점검 중에 먼저 써 보고
--    본 서버는 운영 화면 › 업데이트로 반영한 뒤 점검을 끈다.
--  · 점검이 막는 곳(매칭 · 편지 · AI 대화 · 연락해보기)은 모두 private.in_maintenance() 를 본다 —
--    이제 로그인한 사람이 관리자 · 개발자면 점검이 아닌 것으로 답한다. 운영 콘솔 · 예약 작업은 로그인한 사람이 없어(auth.uid() null)
--    예전과 같다.
--  · 점검 화면을 띄우는 신호(heartbeat 의 maintenance)는 전체 상태(private.maint_global)를 그대로 보낸다 —
--    본 서버에서는 관리자도 점검 화면을 보고, 개발자 서버 앱만 dev_access(my_account) 인 사람에게 점검 화면을 띄우지 않는다.
--  실DB 는 supabase/migrations/20261220140000_dev_server_phase118.sql 을 실행한다 (여러 번 실행해도 같다).
-- ════════════════════════════════════════════════════════════════════
-- 전체 점검 상태 (예전 in_maintenance 그대로)
create or replace function private.maint_global()
returns boolean language sql stable security definer set search_path = '' as $fn$
  select coalesce((select s.maintenance or (s.maintenance_at is not null and s.maintenance_at <= now())
                     from public.app_settings s where s.id), false);
$fn$;
revoke all on function private.maint_global() from public, anon, authenticated;

-- 이 요청을 막아야 하는 점검인가 — 관리자 · 개발자는 아니다
create or replace function private.in_maintenance()
returns boolean language sql stable security definer set search_path = '' as $fn$
  select private.maint_global()
     and not exists (select 1 from private.staff s where s.user_id = auth.uid() and s.role in ('admin', 'developer'));
$fn$;
revoke all on function private.in_maintenance() from public, anon, authenticated;

-- 개발자 서버 들어가기 (schema.sql 의 같은 함수와 같다)
create or replace function public.my_account()
returns jsonb language sql security definer set search_path = public, auth stable as $fn$
  select jsonb_build_object('has_password', coalesce(u.encrypted_password, '') <> '',
                            'name', p.name, 'grade', p.grade, 'name_source', p.source,
                            -- Phase 118 — 개발자 서버에 들어갈 수 있나 (관리자 · 개발자), 점검 중에도 쓸 수 있다
                            'dev_access', exists (select 1 from private.staff s where s.user_id = u.id and s.role in ('admin', 'developer')))
    from auth.users u cross join lateral private.person(u.id) p
   where u.id = auth.uid();
$fn$;

-- 점검 화면 신호는 전체 상태로 (schema.sql 의 heartbeat 와 같아진다)
do $patch$
declare body text := pg_get_functiondef('public.heartbeat(boolean)'::regprocedure);
begin
  if position('private.maint_global()' in body) = 0 then
    execute replace(body, 'private.in_maintenance()', 'private.maint_global()');
  end if;
end
$patch$;
notify pgrst, 'reload schema';
