-- Phase 124 — 로그인 없이 트리 편지 달기 (인스타 링크에서 바로)
-- (Phase 123 을 반영한 실DB 에 실행한다. 여러 번 실행해도 같다)

alter table private.tree_notes add column if not exists guest_id uuid;

-- 신고 대상 계정이 없는 신고 (로그인 없이 단 트리 편지)
alter table private.letter_reports alter column reported_id drop not null;

-- 같은 인터넷 주소의 도배 막기 — 주소 자체가 아니라 바꾼 값만, 하루 뒤 지운다
create table if not exists private.tree_guest_hits (
  ip_hash    text not null,
  created_at timestamptz not null default now()
);
create index if not exists tree_guest_hits_ip on private.tree_guest_hits (ip_hash, created_at);
alter table private.tree_guest_hits enable row level security;

-- 손님의 편지 달기 — ok | not_found | closed | daily_limit | busy | bad_ornament | empty | too_long
--   무료 장식만. 한 브라우저가 한 트리에 하루 3통 · 한 트리가 손님 편지 하루 30통 · 한 인터넷 주소에서 한 시간 100통
--   (기숙사 · 학교 와이파이는 모두 같은 주소라 주소 한도는 넉넉하게). 규칙 필터 · AI 검토는 표의 트리거가 똑같이 한다.
create or replace function public.tree_note_add_guest(p_token uuid, p_ornament text, p_body text, p_guest uuid)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  t private.trees%rowtype;
  h jsonb := nullif(current_setting('request.headers', true), '')::jsonb;
  v_ip text;
  v_price int;
  v_alias text;
  v_body text := btrim(coalesce(p_body, ''));
  v_day timestamptz := ((now() at time zone 'Asia/Seoul')::date)::timestamp at time zone 'Asia/Seoul';
begin
  if p_guest is null then raise exception 'invalid_guest'; end if;
  if not private.xmas_live(false) then return jsonb_build_object('status', 'closed'); end if;
  select * into t from private.trees where token = p_token;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  select o.price into v_price from private.tree_ornaments() o where o.code = p_ornament;
  if v_price is distinct from 0 then return jsonb_build_object('status', 'bad_ornament'); end if;
  if v_body = '' then return jsonb_build_object('status', 'empty'); end if;
  if char_length(v_body) > 300 then return jsonb_build_object('status', 'too_long'); end if;

  v_ip := nullif(btrim(coalesce(h ->> 'cf-connecting-ip', split_part(h ->> 'x-forwarded-for', ',', 1))), '');
  if v_ip is not null then
    v_ip := encode(sha256(convert_to('landy-tree:' || v_ip, 'UTF8')), 'hex');
    perform pg_advisory_xact_lock(hashtext('tree_guest_ip:' || v_ip));
    if (select count(*) from private.tree_guest_hits x where x.ip_hash = v_ip and x.created_at > now() - interval '1 hour') >= 100 then
      return jsonb_build_object('status', 'busy');
    end if;
  end if;
  perform pg_advisory_xact_lock(hashtext('tree_guest:' || t.owner_id::text));
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and n.guest_id = p_guest and n.created_at >= v_day) >= 3 then
    return jsonb_build_object('status', 'daily_limit');
  end if;
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and n.guest_id is not null and n.created_at >= v_day) >= 30 then
    return jsonb_build_object('status', 'busy');
  end if;
  -- 주인이 이 브라우저의 편지를 신고했다 — 달린 것처럼 보이고 버린다 (계정 차단과 같다)
  if exists (select 1 from private.tree_notes n join private.letter_reports r on r.target_type = 'tree' and r.letter_id = n.id
              where n.owner_id = t.owner_id and n.guest_id = p_guest and r.reporter_id = t.owner_id) then
    return jsonb_build_object('status', 'ok');
  end if;

  select n.alias into v_alias from private.tree_notes n where n.owner_id = t.owner_id and n.guest_id = p_guest order by n.id limit 1;
  insert into private.tree_notes (owner_id, sender_id, guest_id, alias, ornament, body)
    values (t.owner_id, null, p_guest, coalesce(v_alias, public.random_alias()), p_ornament, v_body);
  if v_ip is not null then insert into private.tree_guest_hits (ip_hash) values (v_ip); end if;
  perform private.bump(t.owner_id, 'xmas26_tree');
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and not n.hidden) >= 10 then
    perform private.cookie_add(t.owner_id, 50, 'tree10', '');
  end if;
  return jsonb_build_object('status', 'ok');
end
$fn$;
-- 로그인한 학생은 tree_note_add 로 (쿠키 장식 · 차단 · 정지가 걸린다)
revoke all on function public.tree_note_add_guest(uuid, text, text, uuid) from public, authenticated;
grant execute on function public.tree_note_add_guest(uuid, text, text, uuid) to anon;

do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'simbun-purge-tree-hits';
    perform cron.schedule('simbun-purge-tree-hits', '43 * * * *',
      $q$delete from private.tree_guest_hits where created_at < now() - interval '23 hours'$q$);
  end if;
end
$do$;

create or replace function private.auto_report_tree(p_note bigint, p_reason text, p_why text)
returns void language plpgsql security definer set search_path = '' as $fn$
declare n private.tree_notes%rowtype; v_report uuid;
begin
  select * into n from private.tree_notes where id = p_note;
  if not found or (n.sender_id is null and n.guest_id is null) then return; end if;  -- 보낸 사람이 탈퇴했다
  update private.tree_notes set removed = true where id = p_note;
  if exists (select 1 from private.letter_reports where source = 'auto' and target_type = 'tree' and letter_id = p_note) then return; end if;
  insert into private.letter_reports (target_type, letter_id, comment_id, reporter_id, reported_id, reason, note, source)
  values ('tree', p_note, null, null, n.sender_id, p_reason, '[자동 감지] ' || left(coalesce(p_why, ''), 200), 'auto')
  returning id into v_report;
  perform private.tree_copy_evidence(v_report, p_note);
end
$fn$;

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
  if n.sender_id is null and n.guest_id is null then return jsonb_build_object('status', 'ok'); end if;  -- 보낸 사람이 탈퇴했다
  insert into private.letter_reports (target_type, letter_id, comment_id, reporter_id, reported_id, reason, note)
  values ('tree', p_id, null, me, n.sender_id, p_reason, left(coalesce(p_note, ''), 1000))
  returning id into v_report;
  perform private.tree_copy_evidence(v_report, p_id);
  -- 로그인 없이 단 편지 (Phase 124) — 차단 · 정지할 계정이 없다. 그 브라우저의 다음 편지는 tree_note_add_guest 가 버린다
  if n.sender_id is null then return jsonb_build_object('status', 'ok'); end if;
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
notify pgrst, 'reload schema';
