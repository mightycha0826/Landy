-- ════════════════════════════════════════════════════════════════════
--  Phase 110 — 오늘의 크리스마스 미션 (일퀘)  (docs/christmas-2026/PLAN.md 7번)
--
--  · 이벤트 기간(Phase 109 의 xmas_from ~ xmas_until)에만. 매일 00:00 KST 에 미션 묶음에서 3개 —
--    날짜로 정해져 모두에게 같다 (친구와 얘기할 거리).
--  · 진행도는 새로 쌓지 않는다 — my_missions() 가 오늘(KST) 기록을 기존 표에서 그때 센다:
--      chat   새 대화 1번          room_members.joined_at
--      talk   메시지 10개          messages (내 자리)
--      letter 익명편지 1통         dm_msgs (쓴 쪽)
--      rate   매너 평가 1번        private.ratings
--      react  반응 1번             message_reactions (내 자리)
--    쓰기는 "받기"를 누를 때 쿠키 원장 한 줄뿐 (Disk IO 를 늘리지 않는다, Phase 101).
--    트리 · 크리스마스 질문 미션은 Phase 113 · 115 가 private.mission_count 에 더한다.
--  · 보상 (원장 reason · ref — 같은 보상은 한 번만):
--      미션 하나 10   mission · 'YYYY-MM-DD:code'
--      셋 다 끝 +20   mission · 'YYYY-MM-DD:all'   (Phase 111 "개근 루돌프"가 이 줄을 센다)
--      크리스마스 접속 100   attend · 'YYYY-MM-DD'  (트리 공개 시각의 날짜, KST)
--      이벤트 기간 가입 50   signup · ''
--  · 이용 제한 중이거나 시작하기 전이면 받을 수 없다 (not_eligible).
--  실DB 는 supabase/migrations/20261220130000_xmas_missions_phase110.sql 을 실행한다 (여러 번 실행해도 같다).
-- ════════════════════════════════════════════════════════════════════

-- 미션 묶음 — 이름 · 설명 · 목표
create or replace function private.mission_defs()
returns table (code text, title text, descr text, target int) language sql immutable set search_path = '' as $fn$
  values ('chat',   '산타처럼 새 친구 만나기', '새 대화를 1번 시작해요',            1),
         ('talk',   '따뜻한 수다',             '대화에서 메시지를 10개 보내요',      10),
         ('letter', '마음을 담은 편지',        '익명편지를 1통 쓰거나 답장해요',     1),
         ('rate',   '고마운 마음 남기기',      '대화가 끝나면 매너 평가를 남겨요',   1),
         ('react',  '반짝이는 반응',           '메시지에 반응을 1번 남겨요',         1);
$fn$;
revoke all on function private.mission_defs() from public, anon, authenticated;

-- 그날의 미션 3개 — 날짜로 섞어서 모두에게 같다
create or replace function private.missions_of(p_day date)
returns setof text language sql immutable set search_path = '' as $fn$
  select d.code from private.mission_defs() d order by md5(p_day::text || d.code), d.code limit 3;
$fn$;
revoke all on function private.missions_of(date) from public, anon, authenticated;

-- 미션 하나의 오늘 진행 (p_since = 오늘 00:00 KST)
create or replace function private.mission_count(p_user uuid, p_code text, p_since timestamptz)
returns int language sql stable security definer set search_path = '' as $fn$
  select case p_code
    when 'chat' then (select count(*) from public.room_members m where m.user_id = p_user and m.joined_at >= p_since)
    when 'talk' then (select count(*) from public.room_members m
                        join public.messages g on g.room_id = m.room_id and g.sender_seat = m.seat
                       where m.user_id = p_user and g.created_at >= p_since)
    when 'letter' then (select count(*) from private.dm_threads t
                          join private.dm_msgs d on d.thread_id = t.id
                         where (t.sender_id = p_user or t.recipient_id = p_user)
                           and d.from_sender = (t.sender_id = p_user) and d.created_at >= p_since)
    when 'rate' then (select count(*) from private.ratings r where r.rater_id = p_user and r.created_at >= p_since)
    when 'react' then (select count(*) from public.room_members m
                         join public.message_reactions x on x.room_id = m.room_id and x.seat = m.seat
                        where m.user_id = p_user and x.emoji is not null and x.updated_at >= p_since)
    else 0 end::int;
$fn$;
revoke all on function private.mission_count(uuid, text, timestamptz) from public, anon, authenticated;

-- 오늘의 미션 화면 — 미션 3개(진행 · 받았나) · 보너스 · 크리스마스 접속 · 가입 선물 · 쿠키 잔액
create or replace function public.my_missions()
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
  if s.xmas_from is null or s.xmas_until is null or now() < s.xmas_from or now() > s.xmas_until then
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
create or replace function public.mission_claim(p_code text)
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
  if s.xmas_from is null or s.xmas_until is null or now() < s.xmas_from or now() > s.xmas_until then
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

revoke all on function public.my_missions() from public, anon;
revoke all on function public.mission_claim(text) from public, anon;
grant execute on function public.my_missions() to authenticated;
grant execute on function public.mission_claim(text) to authenticated;
notify pgrst, 'reload schema';
