-- Phase 125 — 트리 편지에 이름 적기 "나는 누구인가요?" (선택). 편지가 열린 뒤 트리 주인에게만 보인다
-- (Phase 124 를 반영한 실DB 에 실행한다. 여러 번 실행해도 같다)

alter table private.tree_notes add column if not exists sender_name text check (char_length(sender_name) between 1 and 20);

-- 인자(p_name)가 늘었다 — 옛 판을 지운다. 옛 앱은 이름 없이 그대로 부른다
drop function if exists public.tree_note_add(uuid, text, text, boolean);
drop function if exists public.tree_note_add_guest(uuid, text, text, uuid);

-- 쓴 사람이 스스로 적은 이름 (Phase 125) — 한 줄 20자, 비우면 null. 본문과 같은 규칙 필터
create or replace function private.tree_note_name(p_name text)
returns text language plpgsql stable security definer set search_path = '' as $fn$
declare v text := nullif(left(btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')), 20), ''); bad text;
begin
  bad := private.rule_violation(v);
  if bad is not null then raise exception '%', bad; end if;
  return v;
end
$fn$;
revoke all on function private.tree_note_name(text) from public, anon, authenticated;

create or replace function public.tree_note_add(p_token uuid, p_ornament text, p_body text, p_preview boolean default false, p_name text default null)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  p public.profiles%rowtype;
  t private.trees%rowtype;
  v_price int;
  v_alias text;
  v_name text := private.tree_note_name(p_name);
  v_id bigint;
  v_body text := btrim(coalesce(p_body, ''));
  v_day timestamptz := ((now() at time zone 'Asia/Seoul')::date)::timestamp at time zone 'Asia/Seoul';
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if not private.xmas_live(p_preview) then return jsonb_build_object('status', 'closed'); end if;
  select * into p from public.profiles where id = me;
  if not found or not p.onboarded or p.status <> 'active' or coalesce(p.suspended_until > now(), false) then
    return jsonb_build_object('status', 'not_eligible');
  end if;
  select * into t from private.trees where token = p_token;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  if t.owner_id = me then return jsonb_build_object('status', 'own'); end if;
  select o.price into v_price from private.tree_ornaments() o where o.code = p_ornament;
  if v_price is null then return jsonb_build_object('status', 'bad_ornament'); end if;
  if v_body = '' then return jsonb_build_object('status', 'empty'); end if;
  if char_length(v_body) > 300 then return jsonb_build_object('status', 'too_long'); end if;
  perform pg_advisory_xact_lock(hashtext('tree_note:' || me::text));
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and n.sender_id = me and n.created_at >= v_day) >= 3 then
    return jsonb_build_object('status', 'daily_limit');
  end if;
  if p.cookies < v_price then return jsonb_build_object('status', 'not_enough_cookies', 'cookies', p.cookies); end if;
  -- 주인이 나를 차단했다 — 달린 것처럼 보이고 버린다 (쿠키도 안 쓴다)
  if exists (select 1 from public.blocks b where b.blocker_id = t.owner_id and b.blocked_id = me) then
    return jsonb_build_object('status', 'ok', 'cookies', p.cookies);
  end if;
  -- 같은 트리에는 늘 같은 익명 이름
  select n.alias into v_alias from private.tree_notes n where n.owner_id = t.owner_id and n.sender_id = me order by n.id limit 1;
  insert into private.tree_notes (owner_id, sender_id, alias, sender_name, ornament, body)
    values (t.owner_id, me, coalesce(v_alias, public.random_alias()), v_name, p_ornament, v_body)
    returning id into v_id;
  if v_price > 0 then perform private.cookie_add(me, -v_price, 'ornament', v_id::text); end if;
  -- 크리스마스 뱃지 (Phase 111) — 받은 사람은 트리, 단 사람은 산타
  perform private.bump(t.owner_id, 'xmas26_tree');
  perform private.bump(me, 'xmas26_santa');
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and not n.hidden) >= 10 then
    perform private.cookie_add(t.owner_id, 50, 'tree10', '');
  end if;
  return jsonb_build_object('status', 'ok', 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

create or replace function public.tree_note_add_guest(p_token uuid, p_ornament text, p_body text, p_guest uuid, p_name text default null)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  t private.trees%rowtype;
  h jsonb := nullif(current_setting('request.headers', true), '')::jsonb;
  v_ip text;
  v_price int;
  v_alias text;
  v_name text := private.tree_note_name(p_name);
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
  insert into private.tree_notes (owner_id, sender_id, guest_id, alias, sender_name, ornament, body)
    values (t.owner_id, null, p_guest, coalesce(v_alias, public.random_alias()), v_name, p_ornament, v_body);
  if v_ip is not null then insert into private.tree_guest_hits (ip_hash) values (v_ip); end if;
  perform private.bump(t.owner_id, 'xmas26_tree');
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and not n.hidden) >= 10 then
    perform private.cookie_add(t.owner_id, 50, 'tree10', '');
  end if;
  return jsonb_build_object('status', 'ok');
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
                                  'body', case when v_open then n.body end, 'name', case when v_open then n.sender_name end) order by n.id)
                           from (select * from private.tree_notes where owner_id = me and not hidden and not removed order by id limit 500) n), '[]'::jsonb)));
end
$fn$;

create or replace function private.tree_copy_evidence(p_report uuid, p_note bigint)
returns void language sql security definer set search_path = '' as $fn$
  insert into private.letter_report_evidence (report_id, ord, kind, alias, body, sent_at)
  select p_report, 1, 'tree', n.alias, coalesce('[적은 이름: ' || n.sender_name || '] ', '') || n.body, n.created_at from private.tree_notes n where n.id = p_note
  on conflict do nothing;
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
      select coalesce('[적은 이름: ' || n.sender_name || '] ', '') || n.body, '[]'::jsonb from private.tree_notes n where q.kind = 'tree' and n.id = q.ref_id
    ) x
   where q.status = 'working' and q.claimed_at = now();
  return v_out;
end
$fn$;

revoke all on function public.tree_note_add(uuid, text, text, boolean, text) from public, anon;
grant execute on function public.tree_note_add(uuid, text, text, boolean, text) to authenticated;
revoke all on function public.tree_note_add_guest(uuid, text, text, uuid, text) from public, authenticated;
grant execute on function public.tree_note_add_guest(uuid, text, text, uuid, text) to anon;
notify pgrst, 'reload schema';
