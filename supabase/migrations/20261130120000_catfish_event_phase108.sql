-- Phase 108 — 넷카마 신고 · 운영진이 확인하고 지급하는 금뱃지와 보상.
-- 신고 접수/상태 변경만으로 보상하지 않는다. 기존 운영진 사용자/뱃지 화면에서 지급한다.
insert into private.achievement_defs
  (code, title, description, icon, category, stat, unit, bronze, silver, gold, lower_better, sort, granted)
values ('catfish_killer', '넷카마 킬러',
  '사칭 신고가 확인된 사람 · 최대 채팅방 5개, 랜덤 닉네임 변경권 5개 (계정당 1회)',
  '', 'special', 'catfish_killer', '', 1, 1, 1, false, 40, true)
on conflict (code) do update set title = excluded.title, description = excluded.description,
  icon = excluded.icon, category = excluded.category, stat = excluded.stat, unit = excluded.unit,
  bronze = excluded.bronze, silver = excluded.silver, gold = excluded.gold,
  lower_better = excluded.lower_better, sort = excluded.sort, granted = excluded.granted;

alter table private.reports drop constraint if exists reports_reason_check;
alter table private.reports add constraint reports_reason_check check (reason in
  ('harassment','sexual','spam','personal_info','hate','impersonation','catfish','other','self_harm'));
alter table private.letter_reports drop constraint if exists letter_reports_reason_check;
alter table private.letter_reports add constraint letter_reports_reason_check check (reason in
  ('harassment','sexual','spam','personal_info','hate','impersonation','catfish','other','self_harm'));

-- 기존 RPC의 서명·권한을 보존하고 학생 신고 사유에 추가한다.
do $patch$
declare f regprocedure; body text;
begin
  foreach f in array array['public.report_partner(uuid,text,text)'::regprocedure,
                           'public.dm_report(bigint,text,text)'::regprocedure] loop
    body := pg_get_functiondef(f);
    body := replace(body, '''hate'',''impersonation'',''other''', '''hate'',''impersonation'',''catfish'',''other''');
    execute body;
  end loop;
end
$patch$;

-- 회수 후 재지급해도 변경권은 중복 지급하지 않는다. 학생 UPDATE 권한에는 넣지 않는다.
alter table public.profiles add column if not exists catfish_reward_claimed boolean not null default false;

create or replace function private.catfish_badge_reward()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  if new.code = 'catfish_killer' and new.tier = 3 then
    update public.profiles set nickname_tickets_granted = nickname_tickets_granted + 5,
      catfish_reward_claimed = true
    where id = new.user_id and not catfish_reward_claimed;
  end if;
  return new;
end
$fn$;
revoke all on function private.catfish_badge_reward() from public, anon, authenticated;
drop trigger if exists catfish_badge_reward on private.user_achievements;
create trigger catfish_badge_reward after insert or update of tier on private.user_achievements
  for each row execute function private.catfish_badge_reward();

-- 기본 상한이 이미 5 이상이면 낮추지 않는다. 배지를 회수하면 원래 상한으로 돌아간다.
create or replace function private.room_limit(p_user uuid)
returns int language sql stable security definer set search_path = '' as $fn$
  select greatest(s.max_open_rooms, case when exists (
    select 1 from private.user_achievements a
    where a.user_id = p_user and a.code = 'catfish_killer' and a.tier = 3
  ) then 5 else s.max_open_rooms end)
  from public.app_settings s where s.id;
$fn$;
revoke all on function private.room_limit(uuid) from public, anon, authenticated;

-- 본인·상대 각각의 상한 적용. 기존 함수 서명과 GRANT는 유지한다.
do $patch$
declare f regprocedure; body text;
begin
  foreach f in array array['public.request_match()'::regprocedure,
                           'private.match_available(uuid,boolean)'::regprocedure,
                           'public.friend_contact(uuid)'::regprocedure,
                           'private.match_nudge_due(uuid)'::regprocedure] loop
    body := pg_get_functiondef(f);
    body := replace(body, 'private.open_rooms(c.user_id) < cfg.max_open_rooms',
      'private.open_rooms(c.user_id) < private.room_limit(c.user_id)');
    body := replace(body, 'private.open_rooms(v_target) >= cfg.max_open_rooms',
      'private.open_rooms(v_target) >= private.room_limit(v_target)');
    body := replace(body, 'private.open_rooms(p_me) >= cfg.max_open_rooms',
      'private.open_rooms(p_me) >= private.room_limit(p_me)');
    body := replace(body, 'private.open_rooms(me) >= cfg.max_open_rooms',
      'private.open_rooms(me) >= private.room_limit(me)');
    body := replace(body, 'v_open >= cfg.max_open_rooms', 'v_open >= private.room_limit(me)');
    body := replace(body, '''max'', cfg.max_open_rooms', '''max'', private.room_limit(me)');
    execute body;
  end loop;
  body := pg_get_functiondef('public.my_rooms()'::regprocedure);
  if position('''max_open_rooms''' in body) = 0 then
    body := replace(body, '''others_seeking'',',
      '''max_open_rooms'', private.room_limit(auth.uid()), ''others_seeking'',');
    execute body;
  end if;
end
$patch$;
