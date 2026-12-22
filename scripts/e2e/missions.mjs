import { ROOT, CHROME, OUT } from './_env.mjs';
import { spawn, stopProcess } from './_process.mjs';
import { chromium } from 'playwright-core';
// 오늘의 크리스마스 미션 (Phase 110) — 프로필의 "오늘의 미션" 줄 · 창 · 보상 받기.
//   기간이 아니면(active false) 줄이 없다. 받기는 서버 대답으로 그 자리에서 고치고 다시 묻지 않는다.
const PORT = 5188;
const BASE = `http://localhost:${PORT}`;
const env = { ...process.env, PUBLIC_SUPABASE_URL: 'https://fake-proj.supabase.co', PUBLIC_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_testtesttesttesttest' };
const vite = spawn('npx', ['vite', 'dev', '--port', String(PORT), '--strictPort'], { cwd: ROOT, env, stdio: ['ignore', 'pipe', 'pipe'], detached: true });
let out = ''; vite.stdout.on('data', (d) => (out += d));
for (let i = 0; i < 120 && !out.includes('ready'); i++) await new Promise((r) => setTimeout(r, 500));

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const now = Math.floor(Date.now() / 1000);
const uid = '3f1c2b4a-1111-4222-8333-944455556666';
const jwt = `${b64({ alg: 'HS256', typ: 'JWT' })}.${b64({ sub: uid, role: 'authenticated', aud: 'authenticated', exp: now + 36000, iat: now, email: 'x@cnsa.hs.kr' })}.sig`;
const session = { access_token: jwt, token_type: 'bearer', expires_in: 36000, expires_at: now + 36000, refresh_token: 'rt',
	user: { id: uid, aud: 'authenticated', role: 'authenticated', email: '29999@cnsa.hs.kr', app_metadata: {}, user_metadata: {}, created_at: new Date().toISOString() } };
const iso = (s = 0) => new Date(Date.now() + s * 1000).toISOString();

let pass = 0, fail = 0;
const check = (n, ok, d = '') => { ok ? pass++ : fail++; console.log(`  ${ok ? 'PASS' : 'FAIL'}  ${n}${ok ? '' : '  ' + d}`); };
const browser = await chromium.launch({ executablePath: CHROME });

const M = (active) => active ? {
	active: true, day: '2026-12-23', cookies: 40, until: iso(86400),
	missions: [
		{ code: 'chat', title: '산타처럼 새 친구 만나기', desc: '새 대화를 1번 시작해요', target: 1, reward: 100, progress: 1, claimed: false },
		{ code: 'talk', title: '따뜻한 수다', desc: '대화에서 메시지를 10개 보내요', target: 10, reward: 100, progress: 4, claimed: false },
		{ code: 'react', title: '반짝이는 반응', desc: '메시지에 반응을 1번 남겨요', target: 1, reward: 100, progress: 1, claimed: true }
	],
	bonus: { reward: 20, claimed: false }, attend: null, signup: { reward: 50, claimed: false }
} : { active: false, cookies: 0 };

async function open(active, path = '/') {
	const ctx = await browser.newContext({ viewport: { width: 390, height: 800 } });
	const calls = [];
	await ctx.route('https://fake-proj.supabase.co/**', async (route) => {
		const req = route.request(); const p = new URL(req.url()).pathname;
		const json = (body) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(body) });
		const rpc = p.startsWith('/rest/v1/rpc/') ? p.slice('/rest/v1/rpc/'.length) : null;
		if (rpc) calls.push(rpc);
		if (p === '/auth/v1/token') return json(session);
		if (p.startsWith('/auth/v1/')) return json({});
		if (rpc === 'my_account') return json({ has_password: true, name: '김보냄', grade: 1, name_source: 'roster' });
		if (rpc === 'my_missions') return json(M(active));
		if (rpc === 'mission_claim') { const c = req.postDataJSON()?.p_code; return json(c === 'chat' ? { status: 'ok', reward: 100, cookies: 140 } : { status: 'not_done' }); }
		if (rpc === 'my_rooms') return json({ rooms: [], server_now: iso() });
		if (rpc === 'my_notices') return json({ notices: [], last_seen: 0, personal: [] });
		if (rpc === 'my_achievements') return json({ items: [], featured: [], chosen: [], nickname_tickets: 1 });
		if (rpc === 'reroll_nickname') return json({ status: 'ok', nickname: '반짝여우', tickets: 0 });
		if (p === '/rest/v1/profiles') return json({ id: uid, nickname: '푸른고래', bio: '', interests: ['음악'], mbti: 'INFP', gender: 'm', want: 'f', status: 'active', suspended_until: null, verified: true, onboarded: true, allow_rematch: true, letters_open: true, manner_temp: 36.5, featured_badges: [], cookies: 40 });
		if (p === '/rest/v1/app_settings') return json({ is_open: true, notice: '', room_minutes: 5, msg_max_len: 500, max_open_rooms: 5, ...(active ? { xmas_from: iso(-86400), xmas_open_at: iso(2 * 86400), xmas_until: iso(7 * 86400) } : {}) });
		if (rpc === 'heartbeat') return json({ server_now: iso() });
		if (rpc) return json(null);
		return json([]);
	});
	await ctx.addInitScript((s) => { try { localStorage.setItem('push-asked-v1', '1'); localStorage.setItem('sb-fake-proj-auth-token', JSON.stringify(s)); } catch {} }, session);
	const page = await ctx.newPage();
	await page.goto(BASE + path);
	await page.waitForTimeout(2500);
	return { ctx, page, calls };
}

try {
	console.log('[미션] 이벤트 기간 — 채팅 홈 배너');
	{
		const { ctx, page, calls } = await open(true);
		const row = page.locator('.s-mission');
		check('★ 홈 맨 위 배너 · 슬라이드 넷', await row.waitFor({ timeout: 5000 }).then(() => true, () => false) && (await page.locator('.xb .slide').count()) === 4);
		check('미션 슬라이드: 완료 수 · 쿠키 그림 + 숫자', (await row.textContent())?.includes('2/3') && (await row.locator('[aria-label="쿠키 40개"]').count()) === 1, await row.textContent());
		check('받을 보상이 있으면 점', (await page.locator('.s-mission .dot').count()) === 1);
		await page.screenshot({ path: `${OUT}/xmas-home-banner.png` });
		await page.waitForFunction(() => (document.querySelector('.xb .track')?.scrollLeft ?? 0) > 50, null, { timeout: 8000 }).catch(() => {});
		check('★ 저절로 다음 슬라이드로', (await page.evaluate(() => document.querySelector('.xb .track').scrollLeft)) > 50);
		await page.evaluate(() => document.querySelector('.xb .track').scrollTo({ left: 0 }));
		await page.waitForTimeout(400);
		await row.click();
		await page.waitForTimeout(500);
		check('창에 미션 셋', (await page.getByText('따뜻한 수다').count()) === 1 && (await page.getByText('산타처럼 새 친구 만나기').count()) === 1);
		check('받은 미션은 "받음"', (await page.locator('.got').count()) === 1);
		check('덜 한 미션 · 보너스는 받기 못 누름', await page.locator('li:has-text("따뜻한 수다") .take').isDisabled() && await page.locator('li:has-text("세 개 모두 완료") .take').isDisabled());
		check('가입 선물 줄', (await page.getByText('가입 선물').count()) === 1);
		await page.screenshot({ path: `${OUT}/missions-sheet.png` });
		const before = calls.filter((c) => c === 'my_missions').length;
		await page.locator('li:has-text("산타처럼") .take').click();
		await page.waitForTimeout(600);
		check('받기 → 받음 · 쿠키 140', (await page.locator('.got').count()) === 2 && (await page.locator('[aria-label="쿠키 140개"]').count()) >= 1);
		check('받기 뒤 다시 묻지 않는다', calls.filter((c) => c === 'my_missions').length === before);
		check('받았다는 알림', (await page.getByText('쿠키를 100개 받았어요').count()) >= 1);
		await page.goBack(); await page.waitForTimeout(400);
		await page.getByRole('link', { name: '프로필' }).click();
		check('★ 받은 쿠키가 프로필 수에도 (다시 묻지 않고)', await page.locator('.ck-box [aria-label="쿠키 140개"]').waitFor({ timeout: 4000 }).then(() => true, () => false) && calls.filter((c) => c === 'my_missions').length === before);
		await ctx.close();
	}
	console.log('[미션] 기간 밖');
	{
		const { ctx, page, calls } = await open(false);
		check('기간이 아니면 배너가 없고 묻지도 않는다', (await page.locator('.xb').count()) === 0 && !calls.includes('my_missions'));
		await ctx.close();
	}
	console.log('[프로필] 쿠키 · 닉네임 펜');
	{
		const { ctx, page, calls } = await open(true, '/me');
		check('미션 줄은 프로필에 없다', (await page.locator('.s-mission').count()) === 0);
		check('★ 매너 온도 오른쪽에 쿠키', (await page.locator('.temp .ck-box [aria-label="쿠키 40개"]').count()) === 1);
		check('변경권 줄은 따로 없다', (await page.getByText('닉네임 랜덤 변경권').count()) === 0);
		await page.getByRole('button', { name: '닉네임 바꾸기' }).click();
		check('★ 가운데 창 "이름을 변경하시겠습니까?"', await page.getByRole('dialog').getByText('이름을 변경하시겠습니까?').waitFor({ timeout: 3000 }).then(() => true, () => false));
		check('화면이 어두워진다', (await page.locator('.dim').count()) === 1);
		await page.getByRole('button', { name: '닉네임 변경권' }).click();
		check('★ "닉네임 변경권" 을 누르면 얻는 법', await page.getByText('금 뱃지를 딸 때마다 1장').isVisible());
		await page.screenshot({ path: `${OUT}/nickname-dialog.png` });
		await page.getByRole('button', { name: '변경권 1장으로 바꾸기' }).click();
		check('★ 바꾸면 새 이름', await page.getByRole('dialog').getByText('반짝여우').waitFor({ timeout: 3000 }).then(() => true, () => false) && calls.includes('reroll_nickname'));
		await page.getByRole('button', { name: '확인' }).click();
		await page.waitForTimeout(400);
		check('닫으면 프로필 이름도 바뀐다', (await page.locator('.nick').first().innerText()) === '반짝여우' && (await page.getByRole('dialog').count()) === 0);
		await ctx.close();
	}
} finally {
	await browser.close();
	stopProcess(vite);
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
