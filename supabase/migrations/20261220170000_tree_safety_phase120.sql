-- Phase 120 — 트리 편지 안전: AI 검토 · 주인 신고 · 운영진 내리기
-- (Phase 113 을 반영한 실DB 에 실행한다. 여러 번 실행해도 같다. 함수는 schema.sql 의 같은 함수와 같다)

alter table private.mod_queue drop constraint if exists mod_queue_kind_check;
alter table private.mod_queue add constraint mod_queue_kind_check check (kind in ('message','letter','comment','dm','tree'));
alter table private.letter_reports drop constraint if exists letter_reports_target_type_check;
alter table private.letter_reports add constraint letter_reports_target_type_check check (target_type in ('letter','comment','dm','tree'));
alter table private.tree_notes add column if not exists removed boolean not null default false;

create or replace function public.mod_enqueue()
returns trigger language plpgsql security definer set search_path = public, private as $fn$
begin
  if not coalesce((select ai_moderation from public.app_settings where id), false) then return null; end if;
  if tg_table_name = 'messages' then
    if new.sender_seat = 0 then return null; end if;
    insert into private.mod_queue (kind, ref_id) values ('message', new.id) on conflict do nothing;
  elsif tg_table_name = 'tree_notes' then  -- 트리 편지 (Phase 120)
    insert into private.mod_queue (kind, ref_id) values ('tree', new.id) on conflict do nothing;
  else
    insert into private.mod_queue (kind, ref_id) values ('dm', new.id) on conflict do nothing;
  end if;
  return null;
end
$fn$;

create or replace function public.mod_claim(p_n int default 3)
returns jsonb language plpgsql security definer set search_path = public, private as $fn$
declare
  cfg    public.app_settings%rowtype;
  v_used int;
  v_take int;
  v_out  jsonb;
begin
  select * into cfg from public.app_settings where id;
  if not cfg.ai_moderation then return '[]'::jsonb; end if;

  -- 일일 예산 조회와 작업 예약을 함께 직렬화한다.
  perform pg_advisory_xact_lock(hashtextextended('ai_mod_budget', 0));

  -- 정리: 하루 지난 것은 건너뜀 · 세 번 실패한 것은 오류 · 오래된 기록은 지움 (본문은 원래 없다)
  update private.mod_queue set status = 'skipped', done_at = now()
   where status in ('pending','working') and created_at < now() - interval '1 day';
  update private.mod_queue set status = 'error', done_at = now()
   where status = 'working' and claimed_at < now() - interval '2 minutes' and tries >= 3;
  delete from private.mod_queue where created_at < now() - interval '30 days';
  delete from private.ai_chats where created_at < now() - interval '7 days';

  select coalesce(sum(tries), 0) into v_used from private.mod_queue where claimed_at >= private.ai_day_start();
  v_take := least(greatest(coalesce(p_n, 0), 0), 10, cfg.ai_mod_daily_cap - v_used);
  if v_take <= 0 then return '[]'::jsonb; end if;

  update private.mod_queue q set status = 'working', claimed_at = now(), tries = q.tries + 1
   where q.id in (select id from private.mod_queue
                   where status = 'pending'
                      or (status = 'working' and claimed_at < now() - interval '2 minutes')
                   order by created_at limit v_take
                   for update skip locked);

  -- 원문이 이미 지워졌으면(방 purge 등) 건너뜀
  update private.mod_queue q set status = 'skipped', done_at = now()
   where q.status = 'working' and q.claimed_at = now()
     and not case q.kind
       when 'message' then exists (select 1 from public.messages m where m.id = q.ref_id)
       when 'dm'      then exists (select 1 from private.dm_msgs d where d.id = q.ref_id and d.status = 'visible')
       when 'tree'    then exists (select 1 from private.tree_notes n where n.id = q.ref_id and not n.removed)
       else false end;   -- 옛 공개 편지 · 댓글 (Phase 85 에서 걷어냄)

  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'kind', q.kind, 'text', x.body, 'context', x.ctx)
                            order by q.id), '[]'::jsonb) into v_out
    from private.mod_queue q
    cross join lateral (
      select m.body,
             -- 앞의 메시지 4개 (시간 순) — 같은 사람 = 작성자, 다른 사람 = 상대
             (select coalesce(jsonb_agg(jsonb_build_object('who', case when p.sender_seat = m.sender_seat then '작성자' else '상대' end,
                                                           'text', left(p.body, 300)) order by p.id), '[]'::jsonb)
                from (select * from public.messages p2
                       where p2.room_id = m.room_id and p2.id < m.id and p2.sender_seat <> 0
                       order by p2.id desc limit 4) p) as ctx
        from public.messages m where q.kind = 'message' and m.id = q.ref_id
      union all
      -- 이름 편지 (Phase 23) — 앞의 말 4개 (같은 쪽 = 작성자). 서명(Phase 35)이 있으면 본문 앞에 붙여 같이 검사
      select coalesce('[서명: ' || d.from_nick || '] ', '') || d.body,
             (select coalesce(jsonb_agg(jsonb_build_object('who', case when e.from_sender = d.from_sender then '작성자' else '상대' end,
                                                           'text', left(e.body, 300)) order by e.id), '[]'::jsonb)
                from (select * from private.dm_msgs e2
                       where e2.thread_id = d.thread_id and e2.id < d.id and e2.status = 'visible'
                       order by e2.id desc limit 4) e)
        from private.dm_msgs d where q.kind = 'dm' and d.id = q.ref_id
      union all
      -- 트리 편지 (Phase 120) — 앞뒤 대화가 없다
      select n.body, '[]'::jsonb from private.tree_notes n where q.kind = 'tree' and n.id = q.ref_id
    ) x
   where q.status = 'working' and q.claimed_at = now();
  return v_out;
end
$fn$;

create or replace function public.mod_verdict(p_id bigint, p_flag boolean, p_category text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public, private as $fn$
declare q private.mod_queue%rowtype; v_cat text;
begin
  select * into q from private.mod_queue where id = p_id for update;
  if not found or q.status <> 'working' then return jsonb_build_object('status', 'gone'); end if;
  v_cat := case when p_category in ('harassment','sexual','hate','personal_info','spam','self_harm')
                then p_category else 'other' end;
  update private.mod_queue
     set status = 'done', done_at = now(),
         verdict = jsonb_build_object('flag', coalesce(p_flag, false), 'category', v_cat, 'reason', left(coalesce(p_reason, ''), 200))
   where id = p_id;
  if coalesce(p_flag, false) then
    if q.kind = 'message' then perform private.auto_report_message(q.ref_id, v_cat, p_reason);
    elsif q.kind = 'dm' then perform private.auto_report_dm(q.ref_id, v_cat, p_reason);
    elsif q.kind = 'tree' then perform private.auto_report_tree(q.ref_id, v_cat, p_reason);
    end if;
  end if;
  return jsonb_build_object('status', 'ok', 'flagged', coalesce(p_flag, false));
end
$fn$;

create or replace function public.admin_letter_report(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public, private stable as $fn$
declare r private.letter_reports%rowtype;
begin
  select * into r from private.letter_reports where id = p_id;
  if not found then return null; end if;
  return jsonb_build_object(
    'report', to_jsonb(r),
    'evidence', (select coalesce(jsonb_agg(jsonb_build_object(
                    'ord', e.ord, 'kind', e.kind, 'alias', e.alias, 'body', e.body, 'sent_at', e.sent_at)
                    order by e.ord), '[]'::jsonb)
                   from private.letter_report_evidence e where e.report_id = p_id),
    'target', case when r.target_type = 'tree'
                   then jsonb_build_object('note_removed', (select n.removed from private.tree_notes n where n.id = r.letter_id))
                   else jsonb_build_object('thread_status', (select status from private.dm_threads where id = r.letter_id)) end,
    'reported', (select jsonb_build_object('status', p.status, 'strikes', p.strikes,
                        'suspended_until', p.suspended_until, 'created_at', p.created_at)
                   from public.profiles p where p.id = r.reported_id),
    'history', (select coalesce(jsonb_agg(jsonb_build_object(
                    'id', h.id, 'created_at', h.created_at, 'reason', h.reason, 'status', h.status)
                    order by h.created_at desc), '[]'::jsonb)
                  from private.letter_reports h where h.reported_id = r.reported_id and h.id <> p_id),
    'chat_reports', (select count(*) from private.reports where reported_id = r.reported_id),
    'reporter_filed', (select count(*) from private.letter_reports f where f.reporter_id = r.reporter_id),
    'reporter_dismissed', (select count(*) from private.letter_reports f
                            where f.reporter_id = r.reporter_id and f.status = 'dismissed'));
end
$fn$;

create or replace function public.tree_mine(p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  s public.app_settings%rowtype;
  t private.trees%rowtype;
  v_open boolean;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if not private.xmas_live(p_preview) then return jsonb_build_object('active', false); end if;
  select * into s from public.app_settings where id;
  select * into t from private.trees where owner_id = me;
  if not found then
    return jsonb_build_object('active', true, 'tree', null, 'open_at', s.xmas_open_at, 'server_now', now());
  end if;
  v_open := now() >= s.xmas_open_at;
  return jsonb_build_object('active', true, 'open_at', s.xmas_open_at, 'opened', v_open, 'server_now', now(),
    'tree', jsonb_build_object('token', t.token, 'skin', t.skin,
      'notes', coalesce((select jsonb_agg(jsonb_build_object('id', n.id, 'alias', n.alias, 'ornament', n.ornament, 'at', n.created_at,
                                  'body', case when v_open then n.body end) order by n.id)
                           from (select * from private.tree_notes where owner_id = me and not hidden and not removed order by id limit 500) n), '[]'::jsonb)));
end
$fn$;

create or replace function public.tree_view(p_token uuid, p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  s public.app_settings%rowtype;
  t private.trees%rowtype;
  v_day timestamptz := ((now() at time zone 'Asia/Seoul')::date)::timestamp at time zone 'Asia/Seoul';
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if not private.xmas_live(p_preview) then return jsonb_build_object('status', 'closed'); end if;
  select * into t from private.trees where token = p_token;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  select * into s from public.app_settings where id;
  return jsonb_build_object('status', 'ok', 'own', t.owner_id = me, 'skin', t.skin,
    'owner', (select p.nickname from public.profiles p where p.id = t.owner_id),
    'open_at', s.xmas_open_at, 'server_now', now(),
    'cookies', (select p.cookies from public.profiles p where p.id = me),
    'today', (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and n.sender_id = me and n.created_at >= v_day),
    'notes', coalesce((select jsonb_agg(jsonb_build_object('alias', n.alias, 'ornament', n.ornament) order by n.id)
                         from (select * from private.tree_notes where owner_id = t.owner_id and not hidden and not removed order by id limit 500) n), '[]'::jsonb));
end
$fn$;
drop trigger if exists tree_notes_mod_enqueue on private.tree_notes;
create trigger tree_notes_mod_enqueue after insert on private.tree_notes
  for each row execute function public.mod_enqueue();

-- 신고 시점 사본 — 그 편지 한 통
create or replace function private.tree_copy_evidence(p_report uuid, p_note bigint)
returns void language sql security definer set search_path = '' as $fn$
  insert into private.letter_report_evidence (report_id, ord, kind, alias, body, sent_at)
  select p_report, 1, 'tree', n.alias, n.body, n.created_at from private.tree_notes n where n.id = p_note
  on conflict do nothing;
$fn$;

-- AI 가 걸어 낸 트리 편지 — 자동 신고 + 바로 내림 (편지 하나에 자동 신고 하나)
create or replace function private.auto_report_tree(p_note bigint, p_reason text, p_why text)
returns void language plpgsql security definer set search_path = '' as $fn$
declare n private.tree_notes%rowtype; v_report uuid;
begin
  select * into n from private.tree_notes where id = p_note;
  if not found or n.sender_id is null then return; end if;
  update private.tree_notes set removed = true where id = p_note;
  if exists (select 1 from private.letter_reports where source = 'auto' and target_type = 'tree' and letter_id = p_note) then return; end if;
  insert into private.letter_reports (target_type, letter_id, comment_id, reporter_id, reported_id, reason, note, source)
  values ('tree', p_note, null, null, n.sender_id, p_reason, '[자동 감지] ' || left(coalesce(p_why, ''), 200), 'auto')
  returning id into v_report;
  perform private.tree_copy_evidence(v_report, p_note);
end
$fn$;

-- 트리 주인이 받은 편지 신고 — ok | already | not_found. 신고하면 숨기고 보낸 사람을 차단한다
create or replace function public.tree_note_report(p_id bigint, p_reason text, p_note text default '')
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); n private.tree_notes%rowtype; v_report uuid; v_limit int; v_n int;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if p_reason is null or p_reason not in ('harassment','sexual','spam','personal_info','hate','impersonation','other') then
    raise exception 'invalid_reason';
  end if;
  select * into n from private.tree_notes where id = p_id and owner_id = me;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  update private.tree_notes set hidden = true where id = p_id;
  if exists (select 1 from private.letter_reports where target_type = 'tree' and letter_id = p_id and reporter_id = me) then
    return jsonb_build_object('status', 'already');
  end if;
  if n.sender_id is null then return jsonb_build_object('status', 'ok'); end if;  -- 보낸 사람이 탈퇴했다
  insert into private.letter_reports (target_type, letter_id, comment_id, reporter_id, reported_id, reason, note)
  values ('tree', p_id, null, me, n.sender_id, p_reason, left(coalesce(p_note, ''), 1000))
  returning id into v_report;
  perform private.tree_copy_evidence(v_report, p_id);
  insert into public.blocks (blocker_id, blocked_id) values (me, n.sender_id) on conflict do nothing;

  -- 자동 정지 — 편지 신고와 같이 센다 (dm_report 와 같은 규칙)
  select s.letter_auto_suspend_reports into v_limit from public.app_settings s where s.id;
  select count(distinct reporter_id) into v_n from private.letter_reports
   where reported_id = n.sender_id and status <> 'dismissed' and created_at > now() - interval '30 days';
  if v_n >= v_limit then
    update public.profiles set status = 'suspended' where id = n.sender_id and status = 'active';
    if found then
      insert into private.audit_log (staff_id, action, target_user, report_id, detail)
      values (null, 'auto_suspend_letters', n.sender_id, v_report, jsonb_build_object('distinct_reporters', v_n));
      perform public.close_room(rm.room_id, 'admin') from public.room_members rm where rm.user_id = n.sender_id and rm.open;
    end if;
  end if;
  return jsonb_build_object('status', 'ok');
end
$fn$;

-- 운영진: 트리 편지 내리기 · 다시 보이기 (서버 전용, 기록 남음)
create or replace function public.admin_tree_note_set(p_staff uuid, p_note bigint, p_report uuid, p_removed boolean)
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  perform private.require_staff(p_staff);
  update private.tree_notes set removed = coalesce(p_removed, true) where id = p_note;
  if not found then return false; end if;
  insert into private.audit_log (staff_id, action, report_id, detail)
  values (p_staff, case when coalesce(p_removed, true) then 'remove_tree_note' else 'restore_tree_note' end, p_report,
          jsonb_build_object('note', p_note));
  return true;
end
$fn$;

revoke all on function private.tree_copy_evidence(uuid, bigint), private.auto_report_tree(bigint, text, text) from public, anon, authenticated;
revoke all on function public.tree_note_report(bigint, text, text) from public, anon;
grant execute on function public.tree_note_report(bigint, text, text) to authenticated;
revoke all on function public.admin_tree_note_set(uuid, bigint, uuid, boolean) from public, anon, authenticated;
grant execute on function public.admin_tree_note_set(uuid, bigint, uuid, boolean) to service_role;
notify pgrst, 'reload schema';
