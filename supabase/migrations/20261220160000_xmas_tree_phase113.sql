-- ════════════════════════════════════════════════════════════════════
--  Phase 113 — 내 트리에 편지를 달아줘 (docs/christmas-2026/PLAN.md 2번)
--
--  · 이벤트 기간(private.xmas_live)에 트리를 하나 만든다 (모양 3종). 링크(/t/토큰)를 친구에게 보내면
--    랜디 학생이 장식을 골라 300자 편지를 단다 — 트리 주인에게는 익명 이름만, 한 트리에 하루 3통.
--  · 트리 공개 시각(xmas_open_at, 12/25 00:00) 전에는 주인도 내용을 못 본다 — 서버가 본문을 빼고 준다.
--    방문자는 언제나 장식 · 익명 이름만 본다.
--  · 장식: 기본 4종은 무료, 고급 3종은 20쿠키. 내 트리 편지가 10통이 되면 주인에게 50쿠키 (한 번).
--  · 본문은 채팅 · 편지와 같은 규칙 필터(content_rule_check). 트리 주인이 차단한 사람의 편지는 달린 것처럼 보이고 실제로는 버린다
--    (익명편지와 같다). 주인은 공개 뒤 편지를 숨길 수 있다.
--  · 화면을 열 때 한 번 읽고 쓰기는 누를 때만 (실시간 구독 없음).
--  실DB 는 supabase/migrations/20261220160000_xmas_tree_phase113.sql 을 실행한다 (여러 번 실행해도 같다).
-- ════════════════════════════════════════════════════════════════════
create table if not exists private.trees (
  owner_id   uuid primary key references public.profiles(id) on delete cascade,
  token      uuid not null unique default gen_random_uuid(),
  skin       text not null default 'pine' check (skin in ('pine', 'snow', 'night')),
  created_at timestamptz not null default now()
);
alter table private.trees enable row level security;

create table if not exists private.tree_notes (
  id         bigint generated always as identity primary key,
  owner_id   uuid not null references private.trees(owner_id) on delete cascade,
  sender_id  uuid references public.profiles(id) on delete set null,
  alias      text not null check (char_length(alias) between 1 and 20),
  ornament   text not null check (ornament ~ '^[a-z]{1,12}$'),
  body       text not null check (char_length(btrim(body)) between 1 and 300),
  hidden     boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists tree_notes_owner on private.tree_notes (owner_id, id);
create index if not exists tree_notes_sender on private.tree_notes (sender_id, owner_id, created_at);
alter table private.tree_notes enable row level security;

drop trigger if exists tree_notes_rule_check on private.tree_notes;
create trigger tree_notes_rule_check before insert on private.tree_notes
  for each row execute function public.content_rule_check();

-- 장식 — 기본 무료 4종 · 고급 20쿠키 3종 (그림은 lib/tree.ts)
create or replace function private.tree_ornaments()
returns table (code text, price int) language sql immutable set search_path = '' as $fn$
  values ('ball', 0), ('bell', 0), ('candy', 0), ('sock', 0), ('glass', 20), ('star', 20), ('gift', 20);
$fn$;

-- 내 트리 — 없으면 tree null. 공개 전에는 본문을 뺀다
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
                           from (select * from private.tree_notes where owner_id = me and not hidden order by id limit 500) n), '[]'::jsonb)));
end
$fn$;

-- 트리 만들기 · 모양 바꾸기 — ok | bad_skin | closed
create or replace function public.tree_save(p_skin text, p_preview boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); v_token uuid;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if not private.xmas_live(p_preview) then return jsonb_build_object('status', 'closed'); end if;
  if p_skin is null or p_skin not in ('pine', 'snow', 'night') then return jsonb_build_object('status', 'bad_skin'); end if;
  insert into private.trees (owner_id, skin) values (me, p_skin)
    on conflict (owner_id) do update set skin = excluded.skin
    returning token into v_token;
  return jsonb_build_object('status', 'ok', 'token', v_token);
end
$fn$;

-- 남의 트리 — 장식 · 익명 이름만 (본문은 절대 안 준다). ok | not_found | closed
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
                         from (select * from private.tree_notes where owner_id = t.owner_id and not hidden order by id limit 500) n), '[]'::jsonb));
end
$fn$;

-- 편지 달기 — ok | not_found | own | closed | not_eligible | daily_limit | bad_ornament | not_enough_cookies | empty | too_long
--   규칙 필터에 걸리면 personal_info · blocked_word 오류 (채팅 · 편지와 같다)
create or replace function public.tree_note_add(p_token uuid, p_ornament text, p_body text, p_preview boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  p public.profiles%rowtype;
  t private.trees%rowtype;
  v_price int;
  v_alias text;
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
  insert into private.tree_notes (owner_id, sender_id, alias, ornament, body)
    values (t.owner_id, me, coalesce(v_alias, public.random_alias()), p_ornament, v_body)
    returning id into v_id;
  if v_price > 0 then perform private.cookie_add(me, -v_price, 'ornament', v_id::text); end if;
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and not n.hidden) >= 10 then
    perform private.cookie_add(t.owner_id, 50, 'tree10', '');
  end if;
  return jsonb_build_object('status', 'ok', 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

-- 내 트리의 편지 숨기기 (주인만)
create or replace function public.tree_note_hide(p_id bigint)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'unauthenticated'; end if;
  update private.tree_notes set hidden = true where id = p_id and owner_id = me;
  return found;
end
$fn$;

revoke all on function private.tree_ornaments() from public, anon, authenticated;
revoke all on function public.tree_mine(boolean), public.tree_save(text, boolean), public.tree_view(uuid, boolean),
  public.tree_note_add(uuid, text, text, boolean), public.tree_note_hide(bigint) from public, anon;
grant execute on function public.tree_mine(boolean), public.tree_save(text, boolean), public.tree_view(uuid, boolean),
  public.tree_note_add(uuid, text, text, boolean), public.tree_note_hide(bigint) to authenticated;
notify pgrst, 'reload schema';
