-- Phase 112 — 쿠키 상점: 배경화면 · 프로필 테두리
-- (Phase 109 · 118 · 119 를 반영한 실DB 에 실행한다. 여러 번 실행해도 같다. 함수는 schema.sql 의 같은 함수와 같다)
create table if not exists private.shop_items (
  code          text primary key check (code ~ '^[a-z0-9_]{1,30}$'),
  kind          text not null check (kind in ('wallpaper', 'frame')),
  title         text not null,
  price         int  not null check (price > 0),
  limited_until timestamptz,
  ord           int  not null default 0
);
alter table private.shop_items enable row level security;
insert into private.shop_items (code, kind, title, price, limited_until, ord) values
  ('wp_snow_night', 'wallpaper', '눈 내리는 밤', 200, '2027-01-01 00:00+09', 1),
  ('wp_fireplace',  'wallpaper', '따뜻한 벽난로', 250, '2027-01-01 00:00+09', 2),
  ('wp_aurora',     'wallpaper', '겨울 오로라',   300, '2027-01-01 00:00+09', 3),
  ('fr_snowflake',  'frame',     '눈송이 테두리', 100, '2027-01-01 00:00+09', 1),
  ('fr_ribbon',     'frame',     '리본 테두리',   120, '2027-01-01 00:00+09', 2),
  ('fr_santa',      'frame',     '산타 모자',     150, '2027-01-01 00:00+09', 3)
on conflict (code) do update set kind = excluded.kind, title = excluded.title, price = excluded.price,
  limited_until = excluded.limited_until, ord = excluded.ord;

create table if not exists private.user_items (
  user_id   uuid not null references public.profiles(id) on delete cascade,
  code      text not null references private.shop_items(code),
  kind      text not null,
  equipped  boolean not null default false,
  bought_at timestamptz not null default now(),
  primary key (user_id, code)
);
create unique index if not exists user_items_one_equipped on private.user_items (user_id, kind) where equipped;
alter table private.user_items enable row level security;

-- 지금 낀 것 (없으면 null)
create or replace function private.equipped_item(p_user uuid, p_kind text)
returns text language sql stable security definer set search_path = '' as $fn$
  select u.code from private.user_items u where u.user_id = p_user and u.kind = p_kind and u.equipped limit 1;
$fn$;

-- 상점이 열려 있나 — 이벤트 시작 뒤로 (끝난 뒤에도 산 것을 끼고 뺄 수 있게). 미리 보기는 xmas_live 와 같은 규칙
create or replace function private.shop_open(p_preview boolean default false)
returns boolean language sql stable security definer set search_path = '' as $fn$
  select coalesce((select s.xmas_from is not null and now() >= s.xmas_from from public.app_settings s where s.id), false)
      or private.xmas_live(p_preview);
$fn$;

-- 상점 — {open, cookies, items[{code, kind, title, price, on_sale, owned, equipped}]}
create or replace function public.shop_list(p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'unauthenticated'; end if;
  return jsonb_build_object('open', private.shop_open(p_preview),
    'cookies', (select p.cookies from public.profiles p where p.id = me),
    'items', coalesce((select jsonb_agg(jsonb_build_object('code', i.code, 'kind', i.kind, 'title', i.title, 'price', i.price,
                                 'on_sale', i.limited_until is null or now() < i.limited_until,
                                 'owned', u.code is not null, 'equipped', coalesce(u.equipped, false)) order by i.kind desc, i.ord)
                         from private.shop_items i left join private.user_items u on u.user_id = me and u.code = i.code), '[]'::jsonb));
end
$fn$;

-- 사기 — ok | owned | not_enough_cookies | sold_out | not_found | closed | not_eligible. 사면 바로 낀다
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
  update private.user_items set equipped = false where user_id = me and kind = i.kind and equipped;
  insert into private.user_items (user_id, code, kind, equipped) values (me, i.code, i.kind, true);
  return jsonb_build_object('status', 'ok', 'cookies', (select cookies from public.profiles where id = me));
end
$fn$;

-- 끼기 · 빼기 (산 것만) — 낀 것이 바뀌었으면 true
create or replace function public.item_equip(p_code text, p_on boolean)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); u private.user_items%rowtype;
begin
  if me is null then raise exception 'unauthenticated'; end if;
  select * into u from private.user_items where user_id = me and code = p_code;
  if not found then return false; end if;
  if coalesce(p_on, false) then
    update private.user_items set equipped = false where user_id = me and kind = u.kind and equipped and code <> p_code;
  end if;
  update private.user_items set equipped = coalesce(p_on, false) where user_id = me and code = p_code;
  return true;
end
$fn$;

revoke all on function private.equipped_item(uuid, text), private.shop_open(boolean) from public, anon, authenticated;
revoke all on function public.shop_list(boolean), public.shop_buy(text, boolean), public.item_equip(text, boolean) from public, anon;
grant execute on function public.shop_list(boolean), public.shop_buy(text, boolean), public.item_equip(text, boolean) to authenticated;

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
                            'frame', private.equipped_item(u.id, 'frame'))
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
           'frame',       private.equipped_item(v_other, 'frame'))
    into v
    from public.rooms r
    join public.profiles p on p.id = v_other
    left join public.user_presence up on up.user_id = v_other
   where r.id = p_room;
  return v;
end
$fn$;

notify pgrst, 'reload schema';
