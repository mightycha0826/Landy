-- Phase 123 — 트리 링크는 로그인 없이도 보인다 (손님은 장식만 · 이름과 편지 내용은 없음)
-- (Phase 121 을 반영한 실DB 에 실행한다. 여러 번 실행해도 같다)

create or replace function public.tree_view(p_token uuid, p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare
  me uuid := auth.uid();
  s public.app_settings%rowtype;
  t private.trees%rowtype;
  v_day timestamptz := ((now() at time zone 'Asia/Seoul')::date)::timestamp at time zone 'Asia/Seoul';
begin
  if not private.xmas_live(p_preview) then return jsonb_build_object('status', 'closed'); end if;
  select * into t from private.trees where token = p_token;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  select * into s from public.app_settings where id;
  -- 로그인 안 한 손님 (Phase 123 — 인스타 링크) — 트리 그림만. 주인 이름 · 보낸 사람의 익명 이름은 주지 않는다
  if me is null then
    return jsonb_build_object('status', 'ok', 'own', false, 'skin', t.skin, 'open_at', s.xmas_open_at, 'server_now', now(),
      'notes', coalesce((select jsonb_agg(jsonb_build_object('alias', '', 'ornament', n.ornament) order by n.id)
                           from (select * from private.tree_notes where owner_id = t.owner_id and not hidden and not removed order by id limit 500) n), '[]'::jsonb));
  end if;
  return jsonb_build_object('status', 'ok', 'own', t.owner_id = me, 'skin', t.skin,
    -- 주인은 실명 (Phase 121 — 실명으로 둘러보고 찾아오므로, 익명 닉네임과 잇지 않는다)
    'owner', coalesce((select n.name from private.person(t.owner_id) n), '친구'),
    'open_at', s.xmas_open_at, 'server_now', now(),
    'cookies', (select p.cookies from public.profiles p where p.id = me),
    'today', (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and n.sender_id = me and n.created_at >= v_day),
    'notes', coalesce((select jsonb_agg(jsonb_build_object('alias', n.alias, 'ornament', n.ornament) order by n.id)
                         from (select * from private.tree_notes where owner_id = t.owner_id and not hidden and not removed order by id limit 500) n), '[]'::jsonb));
end
$fn$;
grant execute on function public.tree_view(uuid, boolean) to anon;
notify pgrst, 'reload schema';
