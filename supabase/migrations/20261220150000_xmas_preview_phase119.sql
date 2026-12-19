-- Phase 119 — 크리스마스 미리 보기: 개발자 서버에서 관리자 · 개발자는 이벤트 시작 전에도 본다
-- (Phase 110 을 반영한 실DB 에 실행한다. 여러 번 실행해도 같다. 함수는 schema.sql 의 같은 함수와 같다)

-- 크리스마스 이벤트 중인가 (Phase 119) — p_preview: 개발자 서버 앱이 true 로 부른다.
--   그때 부른 사람이 관리자 · 개발자면 시작 전에도 이벤트 중으로 친다 (미리 보기). 끝난 뒤는 아무도 아니다.
create or replace function private.xmas_live(p_preview boolean default false)
returns boolean language sql stable security definer set search_path = '' as $fn$
  select coalesce((select s.xmas_from is not null and s.xmas_until is not null and now() <= s.xmas_until
                      and (now() >= s.xmas_from
                           or (p_preview and exists (select 1 from private.staff t where t.user_id = auth.uid() and t.role in ('admin', 'developer'))))
                     from public.app_settings s where s.id), false);
$fn$;
revoke all on function private.xmas_live(boolean) from public, anon, authenticated;

-- Phase 119 에서 인자(p_preview)가 늘었다 — 옛 판을 지운다
drop function if exists public.my_missions();
drop function if exists public.mission_claim(text);
create or replace function public.my_missions(p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  s public.app_settings%rowtype;
  p public.profiles%rowtype;
  v_day date := (now() at time zone 'Asia/Seoul')::date;
  v_since timestamptz := v_day::timestamp at time zone 'Asia/Seoul';
  v_list jsonb;
  claimed text[];
begin
  if me is null then raise exception 'unauthenticated'; end if;
  select * into s from public.app_settings where id;
  select * into p from public.profiles where id = me;
  if not private.xmas_live(p_preview) then
    return jsonb_build_object('active', false, 'cookies', p.cookies);
  end if;
  select coalesce(array_agg(l.reason || '|' || l.ref), '{}') into claimed
    from private.cookie_ledger l
   where l.user_id = me and (l.ref like v_day::text || '%' or l.reason = 'signup');
  select jsonb_agg(jsonb_build_object('code', d.code, 'title', d.title, 'desc', d.descr, 'target', d.target, 'reward', 10,
           'progress', least(d.target, private.mission_count(me, d.code, v_since)),
           'claimed', ('mission|' || v_day || ':' || d.code) = any (claimed)) order by m.ord)
    into v_list
    from private.missions_of(v_day) with ordinality m(code, ord)
    join private.mission_defs() d on d.code = m.code;
  return jsonb_build_object(
    'active', true,
    'preview', now() < s.xmas_from, -- 개발자 서버 미리 보기 (Phase 119)
    'day', v_day,
    'cookies', p.cookies,
    'missions', v_list,
    'bonus', jsonb_build_object('reward', 20, 'claimed', ('mission|' || v_day || ':all') = any (claimed)),
    'attend', case when v_day = (s.xmas_open_at at time zone 'Asia/Seoul')::date
                   then jsonb_build_object('reward', 100, 'claimed', ('attend|' || v_day) = any (claimed)) end,
    'signup', case when p.created_at >= s.xmas_from
                   then jsonb_build_object('reward', 50, 'claimed', 'signup|' = any (claimed)) end,
    'until', s.xmas_until);
end
$fn$;

-- 받기 — p_code: 오늘의 미션 코드 · 'all'(셋 다) · 'attend' · 'signup'
--   ok | already | not_done | closed | not_eligible | bad_code
create or replace function public.mission_claim(p_code text, p_preview boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  s public.app_settings%rowtype;
  p public.profiles%rowtype;
  v_day date := (now() at time zone 'Asia/Seoul')::date;
  v_since timestamptz := v_day::timestamp at time zone 'Asia/Seoul';
  v_reason text := 'mission';
  v_ref text;
  v_reward int;
  done boolean;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  select * into s from public.app_settings where id;
  select * into p from public.profiles where id = me;
  if not found or not p.onboarded or p.status <> 'active' or coalesce(p.suspended_until > now(), false) then
    return jsonb_build_object('status', 'not_eligible');
  end if;
  if not private.xmas_live(p_preview) then
    return jsonb_build_object('status', 'closed');
  end if;
  if p_code = 'all' then
    v_ref := v_day || ':all'; v_reward := 20;
    select bool_and(private.mission_count(me, m, v_since) >= d.target) into done
      from private.missions_of(v_day) m join private.mission_defs() d on d.code = m;
  elsif p_code = 'attend' then
    v_reason := 'attend'; v_ref := v_day::text; v_reward := 100;
    done := v_day = (s.xmas_open_at at time zone 'Asia/Seoul')::date;
  elsif p_code = 'signup' then
    v_reason := 'signup'; v_ref := ''; v_reward := 50;
    done := p.created_at >= s.xmas_from;
  elsif p_code in (select private.missions_of(v_day)) then
    v_ref := v_day || ':' || p_code; v_reward := 10;
    done := private.mission_count(me, p_code, v_since) >= (select d.target from private.mission_defs() d where d.code = p_code);
  else
    return jsonb_build_object('status', 'bad_code');
  end if;
  if not coalesce(done, false) then return jsonb_build_object('status', 'not_done'); end if;
  if not private.cookie_add(me, v_reward, v_reason, v_ref) then
    return jsonb_build_object('status', 'already', 'cookies', (select cookies from public.profiles where id = me));
  end if;
  return jsonb_build_object('status', 'ok', 'reward', v_reward, 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

revoke all on function public.my_missions(boolean) from public, anon;
revoke all on function public.mission_claim(text, boolean) from public, anon;
grant execute on function public.my_missions(boolean) to authenticated;
grant execute on function public.mission_claim(text, boolean) to authenticated;

notify pgrst, 'reload schema';
