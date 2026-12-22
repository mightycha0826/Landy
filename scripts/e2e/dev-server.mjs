import { ROOT, CHROME, OUT } from './_env.mjs';
import { spawn, stopProcess } from './_process.mjs';
import { chromium } from 'playwright-core';
// 개발자 서버 (Phase 118) — PUBLIC_DEV_SERVER=1 로 띄운 앱.
//   관리자 · 개발자(my_account.dev_access)는 서버 점검 중에도 홈이 열리고, 위에 "개발자 서버 · 본 서버 점검 중" 표시.
//   학생은 점검이 아니어도 "개발자 서버예요" 안내만 본다.
const PORT = 5187;
const BASE = `http://localhost:${PORT}`;
const env = { ...process.env, PUBLIC_SUPABASE_URL: 'https://fake-proj.supabase.co', PUBLIC_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_testtesttesttesttest', PUBLIC_DEV_SERVER: '1' };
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
const MAINT = { maintenance: true, maintenance_msg: '점검 중이에요', maintenance_until: null };

let pass = 0, fail = 0;
const check = (n, ok, d = '') => { ok ? pass++ : fail++; console.log(`  ${ok ? 'PASS' : 'FAIL'}  ${n}${ok ? '' : '  ' + d}`); };
const browser = await chromium.launch({ executablePath: CHROME });

let missionArgs = null;
async function open({ staff, maint, path = '/' }) {
	const ctx = await browser.newContext({ viewport: { width: 390, height: 800 } });
	await ctx.route('https://fake-proj.supabase.co/**', async (route) => {
		const req = route.request(); const p = new URL(req.url()).pathname;
		const json = (body) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(body) });
		const rpc = p.startsWith('/rest/v1/rpc/') ? p.slice('/rest/v1/rpc/'.length) : null;
		if (p === '/auth/v1/token') return json(session);
		if (p.startsWith('/auth/v1/')) return json({});
		if (rpc === 'my_account') return json({ has_password: true, name: '김운영', grade: 1, name_source: 'roster', dev_access: staff });
		// 크리스마스 미리 보기 (Phase 119) — 개발자 서버 앱은 p_preview 로 묻는다
		if (rpc === 'my_missions') { missionArgs = req.postDataJSON(); return json(missionArgs?.p_preview && staff
			? { active: true, preview: true, cookies: 0, missions: [{ code: 'chat', title: '산타처럼 새 친구 만나기', desc: '새 대화를 1번 시작해요', target: 1, reward: 100, progress: 0, claimed: false }], bonus: { reward: 20, claimed: false }, attend: null, signup: null }
			: { active: false, cookies: 0 }); }
		if (rpc === 'my_rooms') return json({ rooms: [], server_now: iso() });
		if (rpc === 'my_notices') return json({ notices: [], last_seen: 0, personal: [] });
		if (rpc === 'my_achievements') return json({ items: [], featured: [], chosen: [] });
		if (p === '/rest/v1/profiles') return json({ id: uid, nickname: '푸른고래', bio: '', interests: ['음악'], mbti: 'INFP', gender: 'm', want: 'f', status: 'active', suspended_until: null, verified: true, onboarded: true, allow_rematch: true, letters_open: true, manner_temp: 36.5, featured_badges: [] });
		if (p === '/rest/v1/app_settings') return json({ is_open: true, notice: '', room_minutes: 5, msg_max_len: 500, max_open_rooms: 5, ...(maint ? MAINT : {}) });
		if (rpc === 'heartbeat') return json(maint ? { server_now: iso(), maintenance: { msg: MAINT.maintenance_msg, until: null } } : { server_now: iso() });
		if (rpc) return json(null);
		return json([]);
	});
	await ctx.addInitScript((s) => { try { localStorage.setItem('push-asked-v1', '1'); localStorage.setItem('sb-fake-proj-auth-token', JSON.stringify(s)); } catch {} }, session);
	const page = await ctx.newPage();
	await page.goto(BASE + path);
	await page.waitForTimeout(2500);
	return { ctx, page };
}

try {
	console.log('[개발자 서버] 관리자 · 개발자 — 점검 중');
	{
		const { ctx, page } = await open({ staff: true, maint: true });
		check('점검 화면이 뜨지 않는다', (await page.locator('.maint').count()) === 0);
		const ribbon = await page.waitForFunction(() => document.querySelector('.dev-ribbon')?.textContent?.includes('본 서버 점검 중'), null, { timeout: 5000 }).then(() => true, () => false);
		check('개발자 서버 표시에 본 서버 점검 중', ribbon, await page.locator('.dev-ribbon').textContent());
		check('안내 화면도 없다', !(await page.getByText('개발자 서버예요').count()));
		await page.screenshot({ path: `${OUT}/dev-server-staff.png` });
		await ctx.close();
	}
	console.log('[개발자 서버] 크리스마스 미리 보기');
	{
		const { ctx, page } = await open({ staff: true, maint: true, path: '/' });
		const row = page.locator('.s-mission');
		check('★ 홈 배너에 "오늘의 미션 · 미리 보기" (기간 전이어도 관리자 · 개발자는)', await row.waitFor({ timeout: 5000 }).then(async () => (await row.textContent())?.includes('미리 보기'), () => false));
		check('미리 보기로 물었다 (p_preview)', missionArgs?.p_preview === true, JSON.stringify(missionArgs));
		await row.click();
		check('창에 미리 보기 안내', await page.getByText('이벤트 시작 전 미리 보기예요').waitFor({ timeout: 3000 }).then(() => true, () => false));
		await page.screenshot({ path: `${OUT}/dev-server-preview.png` });
		await ctx.close();
	}
	console.log('[개발자 서버] 학생');
	{
		const { ctx, page } = await open({ staff: false, maint: false });
		check('학생은 "개발자 서버예요" 안내', (await page.getByText('개발자 서버예요').count()) === 1);
		check('로그아웃 단추', (await page.getByRole('button', { name: '로그아웃' }).count()) === 1);
		await page.screenshot({ path: `${OUT}/dev-server-student.png` });
		await ctx.close();
	}
	console.log('[개발자 서버] 학생 — 점검 중에도 안내가 먼저');
	{
		const { ctx, page } = await open({ staff: false, maint: true });
		check('점검 화면이 아니라 개발자 서버 안내', (await page.getByText('개발자 서버예요').count()) === 1 && (await page.locator('.maint').count()) === 0);
		await ctx.close();
	}
} finally {
	await browser.close();
	stopProcess(vite);
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
