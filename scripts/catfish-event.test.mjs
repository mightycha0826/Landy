import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';

const db = new PGlite();
const read = p => readFileSync(new URL('../supabase/' + p, import.meta.url), 'utf8');
const one = async (sql, args=[]) => (await db.query(sql,args)).rows[0];
const migration = read('migrations/20261130120000_catfish_event_phase108.sql');
async function as(uid, role, fn) {
  await db.query("select set_config('test.uid', $1, false)",[uid||'']);
  await db.exec(`set role ${role}`);
  try { return await fn(); }
  finally { await db.exec('reset role'); await db.exec("select set_config('test.uid', '', false)"); }
}
const rpc = (u, fn, args=[]) => as(u,'authenticated',async()=> (await one(`select public.${fn}(${args.map((_,i)=>'$'+(i+1)).join(',')}) r`,args)).r);
const grant = (on=true) => as(null,'service_role',()=>one('select public.admin_set_badge($1,$2,$3,$4)',[staff,user,'catfish_killer',on]));
const person = async name => {
  const id=(await one('insert into auth.users(email,email_confirmed_at) values($1,now()) returning id',[`${name}@cnsa.hs.kr`])).id;
  await db.query("update public.profiles set gender='m',want='any',onboarded=true where id=$1",[id]);
  return id;
};
let staff,user;
try {
  await db.exec(read('test-bootstrap.sql'));
  // 기존 배포 스키마에서 마이그레이션이 실제로 작동하는지도 확인한다.
  await db.exec(read('schema.sql').split('-- Phase 108 —')[0]);
  await db.exec(migration);
  await db.exec(migration);
  staff=await person('catfish-staff'); user=await person('catfish-reporter');
  await db.query("insert into private.staff(user_id,role) values($1,'admin')",[staff]);
  await db.exec('update public.app_settings set max_open_rooms=3');
  const tickets=async()=> (await one('select private.nickname_tickets($1) n',[user])).n;
  const cap=async()=> (await one('select private.room_limit($1) n',[user])).n;
  const before=await tickets();
  assert.equal(await cap(),3);
  await assert.rejects(()=>rpc(user,'admin_set_badge',[staff,user,'catfish_killer',true]),/permission denied/);
  await assert.rejects(()=>as(user,'authenticated',()=>db.query('update public.profiles set catfish_reward_claimed=true where id=$1',[user])),/permission denied/);
  await grant();
  assert.equal(await cap(),5);
  assert.equal(await tickets(),before+5);
  assert.equal((await rpc(user,'my_rooms')).max_open_rooms,5);
  assert.equal((await rpc(user,'my_achievements')).items.find(a=>a.code==='catfish_killer').tier,3);
  await grant(); await grant(false); await grant();
  assert.equal(await tickets(),before+5,'재지급해도 변경권은 한 번만');
  await db.exec('update public.app_settings set max_open_rooms=7');
  assert.equal(await cap(),7,'기존 상한을 낮추지 않는다');
  await db.exec('update public.app_settings set max_open_rooms=3');
  // 네 개의 열린 대화가 있어도 보상 소유자는 다섯 번째 대화를 찾을 수 있다.
  const peers=[];
  for(let i=0;i<4;i++) {
    peers.push(await person('catfish-peer'+i));
    const room=(await one("insert into public.rooms(status,armed_at,expires_at,alias1,alias2) values('active',now(),now()+interval '1 hour','신고자','상대') returning id")).id;
    await db.query('insert into public.room_members(room_id,user_id,seat,joined_at) values($1,$2,1,now()),($1,$3,2,now())',[room,user,peers.at(-1)]);
  }
  assert.equal((await rpc(user,'request_match')).status,'waiting');
  await grant(false);
  const full=await rpc(user,'request_match');
  assert.equal(full.status,'full'); assert.equal(full.max,3);
  await grant();
  const fifth=await person('catfish-fifth');
  assert.equal((await rpc(user,'request_match')).status,'waiting');
  const matched=await rpc(fifth,'request_match');
  assert.equal(matched.status,'matched','상대방 후보에게도 개인 상한을 적용한다');
  await rpc(user,'ack_room',[matched.room_id]); await rpc(fifth,'ack_room',[matched.room_id]);
  const limit=await rpc(user,'request_match');
  assert.equal(limit.status,'full'); assert.equal(limit.max,5);
  const room=(await one('select room_id from public.room_members where user_id=$1 order by room_id limit 1',[user])).room_id;
  assert.equal((await rpc(user,'report_partner',[room,'catfish','다른 사람인 척하며 속였어요'])).status,'ok');
  assert.equal((await one('select reason from private.reports where room_id=$1 and reporter_id=$2',[room,user])).reason,'catfish');
  assert.equal(await tickets(),before+5,'신고 접수는 보상을 추가하지 않는다');
  assert.equal((await rpc(user,'dm_report',[999999,'catfish',''])).status,'not_found','편지 신고 RPC도 새 사유를 받는다');
  await assert.rejects(()=>rpc(user,'report_partner',[matched.room_id,'self_harm','']),/invalid_reason/);
  await db.exec(migration);
  assert.equal((await rpc(user,'my_rooms')).max_open_rooms,5);
  console.log('PASS: 마이그레이션 재실행, 관리자 권한, 보상 1회, 개인별 채팅 상한, 실제 매칭·신고');
} finally { await db.close(); }
