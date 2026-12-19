-- Phase 121 — 친구 트리 둘러보기 (실명)
-- (Phase 113 을 반영한 실DB 에 실행한다. 여러 번 실행해도 같다)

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
    -- 주인은 실명 (Phase 121 — 실명으로 둘러보고 찾아오므로, 익명 닉네임과 잇지 않는다)
    'owner', coalesce((select n.name from private.person(t.owner_id) n), '친구'),
    'open_at', s.xmas_open_at, 'server_now', now(),
    'cookies', (select p.cookies from public.profiles p where p.id = me),
    'today', (select count(*) from private.tree_notes n where n.owner_id = t.owner_id and n.sender_id = me and n.created_at >= v_day),
    'notes', coalesce((select jsonb_agg(jsonb_build_object('alias', n.alias, 'ornament', n.ornament) order by n.id)
                         from (select * from private.tree_notes where owner_id = t.owner_id and not hidden and not removed order by id limit 500) n), '[]'::jsonb));
end
$fn$;
create or replace function public.tree_browse(p_q text default '', p_offset int default 0, p_preview boolean default false)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare me uuid := auth.uid(); v_q text := btrim(coalesce(p_q, ''));
begin
  if me is null then raise exception 'unauthenticated'; end if;
  if not private.xmas_live(p_preview) then return jsonb_build_object('status', 'closed'); end if;
  return jsonb_build_object('status', 'ok', 'trees', coalesce((
    select jsonb_agg(jsonb_build_object('token', x.token, 'name', x.name, 'grade', x.grade, 'skin', x.skin, 'count', x.cnt) order by x.name, x.token)
      from (select t.token, t.skin, n.name, n.grade,
                   (select count(*) from private.tree_notes tn where tn.owner_id = t.owner_id and not tn.hidden and not tn.removed) as cnt
              from private.trees t
              join public.profiles p on p.id = t.owner_id
              cross join lateral private.person(p.id) n
             where t.owner_id <> me and p.letters_open and p.onboarded and p.status = 'active'
               and (p.suspended_until is null or p.suspended_until <= now())
               and n.name is not null and (v_q = '' or n.name like '%' || v_q || '%')
               and not private.blocked_between(me, p.id)
             order by n.name, t.token
             offset greatest(coalesce(p_offset, 0), 0) limit 20) x), '[]'::jsonb));
end
$fn$;
revoke all on function public.tree_browse(text, int, boolean) from public, anon;
grant execute on function public.tree_browse(text, int, boolean) to authenticated;
notify pgrst, 'reload schema';
