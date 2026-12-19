import { ROOT, CHROME, OUT } from './_env.mjs';
import { spawn, stopProcess } from './_process.mjs';
import { chromium } from 'playwright-core';
// 쿠키 상점 (Phase 112) — 배경화면 · 프로필 테두리 사기 · 끼기 · 낀 것이 화면에 보이는지.
const PORT = 5190;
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

const items = (owned = {}) => [
	['wp_snow_night', 'wallpaper', '눈 내리는 밤', 200], ['wp_fireplace', 'wallpaper', '따뜻한 벽난로', 250], ['wp_aurora', 'wallpaper', '겨울 오로라', 300],
	['fr_snowflake', 'frame', '눈송이 테두리', 100], ['fr_ribbon', 'frame', '리본 테두리', 120], ['fr_santa', 'frame', '산타 모자', 150]
].map(([code, kind, title, price]) => ({ code, kind, title, price, on_sale: true, owned: !!owned[code], equipped: owned[code] === 'on' }));

async function open(state, path) {
	const ctx = await browser.newContext({ viewport: { width: 390, height: 844 } });
	const calls = [];
	await ctx.route('https://fake-proj.supabase.co/**', async (route) => {
		const req = route.request(); const p = new URL(req.url()).pathname;
		const json = (body) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(body) });
		const rpc = p.startsWith('/rest/v1/rpc/') ? p.slice('/rest/v1/rpc/'.length) : null;
		if (rpc) calls.push({ rpc, args: req.postDataJSON() });
		if (p === '/auth/v1/token') return json(session);
		if (p.startsWith('/auth/v1/')) return json({});
		if (rpc === 'my_account') return json({ has_password: true, name: '김보냄', grade: 1, name_source: 'roster', wallpaper: state.wallpaper ?? null, frame: state.frame ?? null, title: state.title ?? null });
		if (rpc === 'shop_list') return json(state.shop);
		if (rpc === 'shop_buy' && req.postDataJSON().p_code.startsWith('fr_')) state.frame = req.postDataJSON().p_code; // 서버처럼 산 테두리를 기억
		if (rpc === 'shop_buy') return json(state.buy ?? { status: 'ok', cookies: state.shop.cookies - state.shop.items.find((i) => i.code === req.postDataJSON().p_code).price });
		if (rpc === 'item_equip') return json(true);
		if (rpc === 'my_titles') return json([{ code: 'tt_santa_helper', text: '산타의 조수', owned: true, equipped: true, how: '2026 산타 금 뱃지' }, { code: 'tt_rudolph', text: '개근 루돌프', owned: false, equipped: false, how: '2026 개근 루돌프 금 뱃지' }]);
		if (rpc === 'title_equip') return json(true);
		if (rpc === 'my_missions') return json({ active: true, cookies: 300, missions: [], bonus: { reward: 20, claimed: false } });
		if (rpc === 'my_rooms') return json({ rooms: [], server_now: iso() });
		if (rpc === 'my_notices') return json({ notices: [], last_seen: 0, personal: [] });
		if (rpc === 'my_achievements') return json({ items: [], featured: [], chosen: [] });
		if (p === '/rest/v1/profiles') return json({ id: uid, nickname: '푸른고래', bio: '', interests: ['음악'], mbti: 'INFP', gender: 'm', want: 'f', status: 'active', suspended_until: null, verified: true, onboarded: true, allow_rematch: true, letters_open: true, manner_temp: 36.5, featured_badges: [] });
		if (p === '/rest/v1/app_settings') return json({ is_open: true, notice: '', room_minutes: 5, msg_max_len: 500, max_open_rooms: 5 });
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
const has = (page, t) => page.getByText(t).first().waitFor({ timeout: 4000 }).then(() => true, () => false);
const price = (page, n) => page.getByRole('button', { name: `쿠키 ${n}개로 사기` });
const wp = (page) => page.evaluate(() => document.documentElement.dataset.wp ?? null);

try {
	console.log('[상점] 이벤트 전');
	{
		const { ctx, page } = await open({ shop: { open: false, cookies: 0, items: items() } }, '/shop');
		check('닫혀 있으면 안내', await has(page, '이벤트가 시작되면 열려요'));
		await ctx.close();
	}
	console.log('[상점] 사기 · 끼기');
	{
		const { ctx, page, calls } = await open({ shop: { open: true, cookies: 300, items: items() } }, '/shop');
		check('★ 가진 쿠키 · 상품 6개', (await page.locator('.bal [aria-label="쿠키 300개"]').waitFor({ timeout: 4000 }).then(() => true, () => false)) && (await page.locator('.item').count()) === 6);
		check('쿠키 300개로 다 살 수 있다 (300까지 열림)', (await price(page, 300).isEnabled()) && (await price(page, 250).isEnabled()));
		await price(page, 200).click();
		check('★ 배경화면을 사면 바로 낀다 (화면 뒤에 깔림)', (await has(page, '사서 바로 꼈어요')) && (await wp(page)) === 'wp_snow_night'
			&& calls.some((c) => c.rpc === 'shop_buy' && c.args?.p_code === 'wp_snow_night'));
		check('쿠키가 줄고, 남은 쿠키로 못 사는 것은 잠긴다', (await page.locator('.bal [aria-label="쿠키 100개"]').count()) === 1 && (await price(page, 120).isDisabled()) && (await price(page, 100).isEnabled()));
		await page.screenshot({ path: `${OUT}/shop-bought.png`, fullPage: true });
		await page.getByRole('button', { name: '끼는 중 · 빼기' }).click();
		await page.waitForFunction(() => !document.documentElement.dataset.wp);
		check('★ 빼면 배경화면이 사라진다', calls.some((c) => c.rpc === 'item_equip' && c.args?.p_code === 'wp_snow_night' && c.args?.p_on === false));
		await price(page, 100).click();
		await has(page, '사서 바로 꼈어요');
		await page.goto(BASE + '/me');
		await page.waitForTimeout(1500);
		check('★ 산 테두리가 내 프로필 아바타에', (await page.locator('.av .fr.snow').count()) >= 1);
		await ctx.close();
	}
	console.log('[상점] 다시 열었을 때 — 낀 것이 my_account 로 온다');
	{
		const { ctx, page } = await open({ wallpaper: 'wp_aurora', frame: 'fr_santa', title: '산타의 조수', shop: { open: true, cookies: 0, items: items({ wp_aurora: 'on', fr_santa: 'on' }) } }, '/me');
		check('★ 앱을 열면 배경화면이 깔린다', (await wp(page)) === 'wp_aurora');
		check('산타 모자 테두리', (await page.locator('.av .fr.santa').count()) >= 1);
		check('★ 칭호가 닉네임 아래에 (Phase 111)', (await page.locator('.title-chip').first().innerText()) === '산타의 조수');
		await page.getByRole('button', { name: /칭호/ }).click();
		check('★ 칭호 창: 가진 것 · 얻는 법', (await has(page, '2026 개근 루돌프 금 뱃지')) && (await page.getByRole('button', { name: '다는 중 · 떼기' }).count()) === 1);
		await page.getByRole('button', { name: '다는 중 · 떼기' }).click();
		await page.waitForFunction(() => !document.querySelector('.who .title-chip'));
		check('떼면 닉네임 아래에서 사라진다', true);
		await page.keyboard.press('Escape');
		await page.waitForTimeout(400);
		check('프로필에서 상점으로 가는 줄', (await page.getByRole('link', { name: /쿠키 상점/ }).count()) === 1);
		await page.screenshot({ path: `${OUT}/shop-me.png` });
		await page.getByRole('link', { name: /쿠키 상점/ }).click();
		check('가진 것은 "끼는 중"', (await has(page, '끼는 중 · 빼기')) && (await page.getByRole('button', { name: '끼는 중 · 빼기' }).count()) === 2);
		await ctx.close();
	}
} finally {
	await browser.close();
	stopProcess(vite);
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
