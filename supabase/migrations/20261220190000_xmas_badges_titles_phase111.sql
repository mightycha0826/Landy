-- Phase 111 — 크리스마스 뱃지 · 칭호
-- (Phase 112 · 113 을 반영한 실DB 에 실행한다. 여러 번 실행해도 같다. 함수는 schema.sql 의 같은 함수와 같다)
insert into private.achievement_defs (code, title, description, icon, category, stat, unit, bronze, silver, gold, lower_better, sort) values
  ('xmas26_tree',    '2026 크리스마스 트리', '내 트리에 받은 편지',  '', 'special', 'xmas26_tree',    '통', 1, 10, 30, false, 50),
  ('xmas26_santa',   '2026 산타',           '친구 트리에 단 편지',  '', 'special', 'xmas26_santa',   '통', 1,  5, 15, false, 51),
  ('xmas26_mission', '2026 개근 루돌프',     '미션 3개를 다 한 날', '', 'special', 'xmas26_mission', '일', 1,  4,  8, false, 52)
on conflict (code) do update
  set title = excluded.title, description = excluded.description, icon = excluded.icon, category = excluded.category,
      stat = excluded.stat, unit = excluded.unit, bronze = excluded.bronze, silver = excluded.silver, gold = excluded.gold,
      lower_better = excluded.lower_better, sort = excluded.sort;

create table if not exists private.title_defs (
  code       text primary key check (code ~ '^[a-z0-9_]{1,30}$'),
  text       text not null check (char_length(text) between 1 and 12),
  source     text not null check (source in ('badge', 'shop', 'staff')),
  badge_code text references private.achievement_defs(code),
  ord        int  not null default 0
);
alter table private.title_defs enable row level security;
insert into private.title_defs (code, text, source, badge_code, ord) values
  ('tt_tree_star',    '인기 트리',   'badge', 'xmas26_tree',    1),
  ('tt_santa_helper', '산타의 조수', 'badge', 'xmas26_santa',   2),
  ('tt_rudolph',      '개근 루돌프', 'badge', 'xmas26_mission', 3),
  ('tt_regular',      '산타의 단골', 'shop',  null,             4),
  ('tt_landy_helper', '랜디 도우미', 'staff', null,             5)
on conflict (code) do update set text = excluded.text, source = excluded.source, badge_code = excluded.badge_code, ord = excluded.ord;

create table if not exists private.user_titles (
  user_id  uuid not null references public.profiles(id) on delete cascade,
  code     text not null references private.title_defs(code),
  equipped boolean not null default false,
  got_at   timestamptz not null default now(),
  primary key (user_id, code)
);
create unique index if not exists user_titles_one_equipped on private.user_titles (user_id) where equipped;
alter table private.user_titles enable row level security;

-- 상점 칭호 (산타의 단골) — 상점 상품 종류에 title
alter table private.shop_items drop constraint if exists shop_items_kind_check;
alter table private.shop_items add constraint shop_items_kind_check check (kind in ('wallpaper', 'frame', 'title'));
insert into private.shop_items (code, kind, title, price, limited_until, ord) values
  ('tt_regular', 'title', '칭호 · 산타의 단골', 300, '2027-01-01 00:00+09', 1)
on conflict (code) do update set kind = excluded.kind, title = excluded.title, price = excluded.price,
  limited_until = excluded.limited_until, ord = excluded.ord;

-- 금 뱃지를 따면 그 뱃지의 칭호를 준다
create or replace function private.badge_title_grant()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  if new.tier = 3 then
    insert into private.user_titles (user_id, code)
    select new.user_id, t.code from private.title_defs t where t.badge_code = new.code
    on conflict do nothing;
  end if;
  return new;
end
$fn$;
drop trigger if exists user_achievements_title on private.user_achievements;
create trigger user_achievements_title after insert or update of tier on private.user_achievements
  for each row execute function private.badge_title_grant();
-- 이미 금을 딴 사람 (다시 실행해도 같다)
insert into private.user_titles (user_id, code)
select a.user_id, t.code from private.user_achievements a join private.title_defs t on t.badge_code = a.code where a.tier = 3
on conflict do nothing;

-- 지금 단 칭호의 글 (없으면 null)
create or replace function private.title_of(p_user uuid)
returns text language sql stable security definer set search_path = '' as $fn$
  select d.text from private.user_titles u join private.title_defs d on d.code = u.code where u.user_id = p_user and u.equipped limit 1;
$fn$;

-- 내 칭호 — 전부 (가진 것 · 단 것 · 얻는 법)
create or replace function public.my_titles()
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'unauthenticated'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('code', d.code, 'text', d.text, 'owned', u.code is not null,
            'equipped', coalesce(u.equipped, false),
            'how', case d.source when 'badge' then (select a.title from private.achievement_defs a where a.code = d.badge_code) || ' 금 뱃지'
                                 when 'shop' then '쿠키 상점' else '운영진이 줘요' end) order by d.ord)
    from private.title_defs d left join private.user_titles u on u.user_id = me and u.code = d.code), '[]'::jsonb);
end
$fn$;

-- 칭호 달기 (null 이면 떼기) — 가진 것만
create or replace function public.title_equip(p_code text)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if p_code is not null and not exists (select 1 from private.user_titles where user_id = me and code = p_code) then return false; end if;
  update private.user_titles set equipped = false where user_id = me and equipped and code is distinct from p_code;
  if p_code is not null then update private.user_titles set equipped = true where user_id = me and code = p_code; end if;
  return true;
end
$fn$;

-- 운영진: 칭호 주기 (서버 전용, 기록 남음)
create or replace function public.admin_grant_title(p_staff uuid, p_user uuid, p_code text)
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  perform private.require_staff(p_staff);
  if not exists (select 1 from private.title_defs where code = p_code) then return false; end if;
  insert into private.user_titles (user_id, code) values (p_user, p_code) on conflict do nothing;
  if not found then return false; end if;
  insert into private.audit_log (staff_id, action, target_user, detail) values (p_staff, 'grant_title', p_user, jsonb_build_object('code', p_code));
  return true;
end
$fn$;

revoke all on function private.badge_title_grant(), private.title_of(uuid) from public, anon, authenticated;
revoke all on function public.my_titles(), public.title_equip(text) from public, anon;
grant execute on function public.my_titles(), public.title_equip(text) to authenticated;
revoke all on function public.admin_grant_title(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.admin_grant_title(uuid, uuid, text) to service_role;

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
  if p_code = 'all' then perform private.bump(me, 'xmas26_mission'); end if;  -- 2026 개근 루돌프 뱃지 (Phase 111)
  return jsonb_build_object('status', 'ok', 'reward', v_reward, 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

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
  -- 크리스마스 뱃지 (Phase 111) — 받은 사람은 트리, 단 사람은 산타
  perform private.bump(t.owner_id, 'xmas26_tree');
  perform private.bump(me, 'xmas26_santa');
  if (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and not n.hidden) >= 10 then
    perform private.cookie_add(t.owner_id, 50, 'tree10', '');
  end if;
  return jsonb_build_object('status', 'ok', 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

create or replace function public.my_account()
returns jsonb language plpgsql security definer set search_path = public, auth stable as $fn$
-- plpgsql (Phase 112) — 뒤에서 만드는 상점 표를 부를 때 확인하도록 (sql 함수는 만들 때 확인한다)
begin
  return (select jsonb_build_object('has_password', coalesce(u.encrypted_password, '') <> '',
                            'name', p.name, 'grade', p.grade, 'name_source', p.source,
                            -- Phase 118 — 개발자 서버에 들어갈 수 있나 (관리자 · 개발자), 점검 중에도 쓸 수 있다
                            'dev_access', exists (select 1 from private.staff s where s.user_id = u.id and s.role in ('admin', 'developer')),
                            -- Phase 112 — 쿠키 상점에서 산 것 중 지금 낀 배경화면 · 프로필 테두리 (없으면 null)
                            'wallpaper', private.equipped_item(u.id, 'wallpaper'),
                            'frame', private.equipped_item(u.id, 'frame'),
                            -- Phase 111 — 단 칭호 (글, 없으면 null)
                            'title', private.title_of(u.id))
    from auth.users u cross join lateral private.person(u.id) p
   where u.id = auth.uid());
end
$fn$;

create or replace function public.partner_profile(p_room uuid)
returns jsonb language plpgsql security definer set search_path = public, private stable as $fn$
declare s smallint; v jsonb; v_other uuid;
begin
  s := public.my_seat(p_room);
  if s is null then raise exception 'not_member'; end if;
  select user_id into v_other from public.room_members where room_id = p_room and seat <> s;
  select jsonb_build_object(
           'nickname',    case when s = 1 then r.alias2 else r.alias1 end,
           'bio',         p.bio,
           'interests',   to_jsonb(p.interests),
           'mbti',        p.mbti,
           'manner_temp', p.manner_temp,
           -- 랜덤채팅에서 숨긴 뱃지는 빼고 (Phase 84 — 정하지 않았으면 CNSA 뱃지는 숨김)
           'badges',      private.featured_for(v_other, 'chat'),
           'badge_count', (select count(*) from private.user_achievements a join private.achievement_defs d on d.code = a.code
                            where a.user_id = v_other and private.badge_chat_visible(p.badge_chat, d.code, d.category)),
           'online',      coalesce(up.online_until > now(), false),
           -- 프로필 테두리 (Phase 112 — 쿠키 상점)
           'frame',       private.equipped_item(v_other, 'frame'),
           'title',       private.title_of(v_other))  -- 칭호 (Phase 111)
    into v
    from public.rooms r
    join public.profiles p on p.id = v_other
    left join public.user_presence up on up.user_id = v_other
   where r.id = p_room;
  return v;
end
$fn$;

create or replace function public.anon_friends()
returns jsonb language plpgsql volatile security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); v jsonb;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  delete from private.friend_cards where viewer = me or created_at < now() - interval '1 hour';
  with x as (
    select p.id, p.bio, p.interests, p.mbti, p.manner_temp
      from public.profiles p
     where p.id <> me and p.verified and p.onboarded
       and p.status = 'active' and (p.suspended_until is null or p.suspended_until <= now())
       and (p.bio <> '' or p.mbti is not null or cardinality(p.interests) > 0)
       and not private.blocked_between(me, p.id)
     order by random()
     limit 10),
  c as (insert into private.friend_cards (viewer, target) select me, x.id from x returning token, target)
  select jsonb_agg(jsonb_build_object(
           'token',       c.token,
           'nickname',    public.random_alias(),
           'bio',         x.bio,
           'interests',   to_jsonb(x.interests),
           'mbti',        x.mbti,
           'manner_temp', x.manner_temp,
           'badges',      private.featured_for(x.id, 'chat'),
           'title',       private.title_of(x.id),  -- 칭호 (Phase 111)
           'online',      coalesce((select up.online_until > now() from public.user_presence up where up.user_id = x.id), false)))
    into v from x join c on c.target = x.id;
  return coalesce(v, '[]'::jsonb);
end
$fn$;

create or replace function public.shop_list(p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'unauthenticated'; end if;
  return jsonb_build_object('open', private.shop_open(p_preview),
    'cookies', (select p.cookies from public.profiles p where p.id = me),
    'items', coalesce((select jsonb_agg(jsonb_build_object('code', i.code, 'kind', i.kind, 'title', i.title, 'price', i.price,
                                 'on_sale', i.limited_until is null or now() < i.limited_until,
                                 'owned', u.code is not null,
                                 -- 칭호(Phase 111)는 칭호 표에서 단다
                                 'equipped', case when i.kind = 'title' then coalesce((select t.equipped from private.user_titles t where t.user_id = me and t.code = i.code), false)
                                                  else coalesce(u.equipped, false) end) order by i.kind desc, i.ord)
                         from private.shop_items i left join private.user_items u on u.user_id = me and u.code = i.code), '[]'::jsonb));
end
$fn$;

create or replace function public.shop_buy(p_code text, p_preview boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); p public.profiles%rowtype; i private.shop_items%rowtype;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if not private.shop_open(p_preview) then return jsonb_build_object('status', 'closed'); end if;
  select * into p from public.profiles where id = me;
  if not found or not p.onboarded or p.status <> 'active' or coalesce(p.suspended_until > now(), false) then
    return jsonb_build_object('status', 'not_eligible');
  end if;
  select * into i from private.shop_items where code = p_code;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  if exists (select 1 from private.user_items u where u.user_id = me and u.code = p_code) then
    return jsonb_build_object('status', 'owned', 'cookies', p.cookies);
  end if;
  if i.limited_until is not null and now() >= i.limited_until then return jsonb_build_object('status', 'sold_out'); end if;
  if p.cookies < i.price then return jsonb_build_object('status', 'not_enough_cookies', 'cookies', p.cookies); end if;
  if not private.cookie_add(me, -i.price, 'shop', i.code) then return jsonb_build_object('status', 'owned', 'cookies', p.cookies); end if;
  if i.kind = 'title' then  -- 칭호 (Phase 111) — 칭호 표에 넣고 바로 단다
    insert into private.user_items (user_id, code, kind, equipped) values (me, i.code, i.kind, false);
    insert into private.user_titles (user_id, code) values (me, i.code) on conflict do nothing;
    perform public.title_equip(i.code);
  else
    update private.user_items set equipped = false where user_id = me and kind = i.kind and equipped;
    insert into private.user_items (user_id, code, kind, equipped) values (me, i.code, i.kind, true);
  end if;
  return jsonb_build_object('status', 'ok', 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

create or replace function public.item_equip(p_code text, p_on boolean)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); u private.user_items%rowtype;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  select * into u from private.user_items where user_id = me and code = p_code;
  if not found then return false; end if;
  if u.kind = 'title' then return public.title_equip(case when coalesce(p_on, false) then p_code end); end if;  -- Phase 111
  if coalesce(p_on, false) then
    update private.user_items set equipped = false where user_id = me and kind = u.kind and equipped and code <> p_code;
  end if;
  update private.user_items set equipped = coalesce(p_on, false) where user_id = me and code = p_code;
  return true;
end
$fn$;

notify pgrst, 'reload schema';
