import { ROOT, CHROME, OUT } from './_env.mjs';
import { spawn, stopProcess } from './_process.mjs';
import { chromium } from 'playwright-core';
import { writeFileSync } from 'node:fs';
// 내 트리에 편지를 달아줘 (Phase 113) — 트리 만들기 · 공개 전 잠금 · 공개 뒤 읽기 · 친구 트리에 달기.
const PORT = 5189;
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

const TOKEN = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
const notes = (n, body) => Array.from({ length: n }, (_, i) => ({ id: i + 1, alias: ['말랑수달', '새벽펭귄', '노란자몽'][i % 3], ornament: ['ball', 'bell', 'star', 'gift', 'candy', 'sock', 'glass'][i % 7], at: iso(-i * 60), body: body ? `편지 ${i + 1}번이에요. 메리 크리스마스!` : null, name: body && i === 1 ? '김하늘' : null }));

async function open(state, path) {
	const ctx = await browser.newContext({ viewport: { width: 390, height: 844 } });
	const calls = [];
	let mine = state.mine;
	await ctx.route('https://fake-proj.supabase.co/**', async (route) => {
		const req = route.request(); const p = new URL(req.url()).pathname;
		const json = (body) => route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(body) });
		const rpc = p.startsWith('/rest/v1/rpc/') ? p.slice('/rest/v1/rpc/'.length) : null;
		if (rpc) calls.push({ rpc, args: req.postDataJSON() });
		if (p === '/auth/v1/token') return json(session);
		if (p.startsWith('/auth/v1/')) return json({});
		if (rpc === 'my_account') return json({ has_password: true, name: '김보냄', grade: 1, name_source: 'roster' });
		if (rpc === 'tree_mine') return json(mine);
		if (rpc === 'tree_save') { mine = { ...mine, tree: { token: TOKEN, skin: req.postDataJSON().p_skin, notes: [] } }; return json({ status: 'ok', token: TOKEN }); }
		if (rpc === 'tree_note_hide') return json(true);
		if (rpc === 'tree_note_report') return json({ status: 'ok' });
		if (rpc === 'tree_view') return json(state.view);
		if (rpc === 'tree_note_add') return json(state.add ?? { status: 'ok', cookies: 0 });
		if (rpc === 'tree_note_add_guest') return json(state.add ?? { status: 'ok' });
		if (rpc === 'tree_browse') { const off = req.postDataJSON().p_offset; return json({ status: 'ok', trees: off ? [] : [['김하나', 'pine', 3], ['박두리', 'snow', 0], ['이세나', 'night', 15]].map(([name, skin, count], i) => ({ token: TOKEN.slice(0, -1) + i, name, grade: 1, skin, count })) }); }
		if (rpc === 'dm_mailbox') return json({ letters: [], folders: [] });
		if (rpc === 'my_rooms') return json({ rooms: [], server_now: iso() });
		if (rpc === 'my_notices') return json({ notices: [], last_seen: 0, personal: [] });
		if (rpc === 'my_achievements') return json({ items: [], featured: [], chosen: [] });
		if (p === '/rest/v1/profiles') return json({ id: uid, nickname: '푸른고래', bio: '', interests: ['음악'], mbti: 'INFP', gender: 'm', want: 'f', status: 'active', suspended_until: null, verified: true, onboarded: true, allow_rematch: true, letters_open: true, manner_temp: 36.5, featured_badges: [] });
		if (p === '/rest/v1/app_settings') return json({ is_open: true, notice: '', room_minutes: 5, msg_max_len: 500, max_open_rooms: 5, ...(state.xmas === false ? {} : { xmas_from: iso(-86400), xmas_open_at: iso(3 * 86400), xmas_until: iso(7 * 86400) }) });
		if (rpc === 'heartbeat') return json({ server_now: iso() });
		if (rpc) return json(null);
		return json([]);
	});
	if (!state.guest) await ctx.addInitScript((s) => { try { localStorage.setItem('push-asked-v1', '1'); localStorage.setItem('sb-fake-proj-auth-token', JSON.stringify(s)); } catch {} }, session);
	const page = await ctx.newPage();
	await page.goto(BASE + path);
	await page.waitForTimeout(2500);
	return { ctx, page, calls };
}
const has = (page, t) => page.getByText(t).first().waitFor({ timeout: 4000 }).then(() => true, () => false);

try {
	console.log('[트리] 처음 — 만들기');
	{
		const { ctx, page, calls } = await open({ mine: { active: true, tree: null, open_at: iso(3 * 86400) } }, '/tree');
		check('★ "내 트리 만들기" · 모양 3종', (await has(page, '내 트리 만들기')) && (await page.getByRole('radio').nth(2).waitFor({ timeout: 4000 }).then(() => true, () => false)) && (await page.getByRole('radio').count()) === 3);
		await page.getByRole('radio', { name: /별밤/ }).click();
		await page.getByRole('button', { name: '이 모양으로 만들기' }).click();
		check('★ 만들면 "편지 0통이 도착했어요"', await has(page, '통이 도착했어요'));
		check('고른 모양으로 저장', calls.some((c) => c.rpc === 'tree_save' && c.args?.p_skin === 'night'));
		check('스토리에 공유하기 단추', (await page.getByRole('button', { name: '스토리에 공유하기' }).count()) === 1);
		await ctx.close();
	}
	console.log('[트리] 공개 전');
	{
		const { ctx, page } = await open({ mine: { active: true, opened: false, open_at: iso(3 * 86400), tree: { token: TOKEN, skin: 'snow', notes: notes(14, false) } } }, '/tree');
		check('★ 편지 14개 · D-3', (await has(page, '14')) && (await has(page, 'D-3')));
		check('한 쪽에 장식 12개 · 쪽 넘기기', (await page.locator('.orn').count()) === 2 && (await page.getByText('2 / 2').count()) === 1, String(await page.locator('.orn').count()));
		await page.screenshot({ path: `${OUT}/tree-mine-locked.png` });
		await page.locator('.orn').first().click();
		check('★ 공개 전엔 장식을 눌러도 안 열린다', (await has(page, '크리스마스에 열어 볼 수 있어요')) && (await page.locator('.body').count()) === 0);
		await ctx.close();
	}
	console.log('[트리] 스토리에 공유하기');
	{
		const { ctx, page } = await open({ mine: { active: true, opened: false, open_at: iso(3 * 86400), tree: { token: TOKEN, skin: 'night', notes: notes(12, false) } } }, '/tree');
		await page.evaluate(() => {
			window.shared = [];
			navigator.canShare = () => true;
			navigator.share = async (d) => void window.shared.push(d);
			Object.defineProperty(navigator, 'clipboard', { value: { writeText: async (t) => void (window.copied = t) } });
		});
		await page.getByRole('button', { name: '스토리에 공유하기' }).click();
		const img = page.getByRole('img', { name: '내 트리 스토리 이미지' });
		await img.waitFor({ timeout: 6000 }).catch(() => {});
		await page.waitForTimeout(400);
		await page.screenshot({ path: `${OUT}/tree-story-sheet.png` });
		await page.getByRole('button', { name: '링크 복사하고 공유하기' }).click();
		const r = await page.evaluate(async () => {
			const f = window.shared[0]?.files?.[0];
			if (!f) return null;
			const b = await createImageBitmap(f);
			const bytes = new Uint8Array(await f.arrayBuffer());
			let s = ''; for (let i = 0; i < bytes.length; i += 8192) s += String.fromCharCode(...bytes.subarray(i, i + 8192));
			return { type: f.type, w: b.width, h: b.height, keys: Object.keys(window.shared[0]), copied: window.copied, png: btoa(s) };
		});
		if (r) writeFileSync(`${OUT}/tree-story.png`, Buffer.from(r.png, 'base64'));
		check('★ 1080×1920 그림을 공유하고 내 트리 링크를 복사', r?.type === 'image/png' && r.w === 1080 && r.h === 1920 && r.keys.join() === 'files' && r.copied === `${BASE}/t/${TOKEN}`, JSON.stringify({ ...r, png: 0 }));
		await page.getByRole('button', { name: '링크만 보내기' }).click();
		check('링크만 보내기는 주소로', await page.evaluate((t) => window.shared[1]?.url.endsWith(t), TOKEN));
		await ctx.close();
	}
	console.log('[트리] 공개 뒤');
	{
		const { ctx, page, calls } = await open({ mine: { active: true, opened: true, open_at: iso(-3600), tree: { token: TOKEN, skin: 'pine', notes: notes(5, true) } } }, '/tree');
		await page.locator('.orn').first().click();
		check('★ 장식을 누르면 편지 · 익명 이름', (await has(page, '편지 1번이에요')) && (await has(page, '익명 · 말랑수달')));
		await page.getByRole('button', { name: '이 편지 숨기기' }).click();
		await page.waitForTimeout(500);
		check('숨기면 장식이 하나 줄어든다', (await page.locator('.orn').count()) === 4 && calls.some((c) => c.rpc === 'tree_note_hide' && c.args?.p_id === 1));
		// 신고 (Phase 120) — 사유를 고르고 신고하면 그 편지는 사라지고 보낸 사람은 차단된다
		check('★ 트리에는 익명 이름만 (적은 이름은 없다)', (await page.getByText('김하늘').count()) === 0);
		await page.locator('.orn').first().click();
		check('★ 열면 쓴 사람이 적은 이름', (await page.getByRole('dialog').getByRole('heading', { name: '김하늘' }).waitFor({ timeout: 3000 }).then(() => true, () => false)) && (await has(page, '새벽펭귄 · 쓴 사람이 적은 이름')));
		await page.waitForTimeout(400);
		await page.screenshot({ path: `${OUT}/tree-note-name.png` });
		await page.getByRole('button', { name: '신고하기' }).click();
		check('신고 사유 · 넷카마는 없다', (await page.getByRole('button', { name: '욕설·괴롭힘' }).count()) === 1 && (await page.getByRole('button', { name: '넷카마 신고' }).count()) === 0);
		await page.getByRole('button', { name: '욕설·괴롭힘' }).click();
		await page.getByRole('button', { name: '신고하기' }).click();
		check('★ 신고 → 서버에 그 편지 · 사유, 장식이 사라진다', await has(page, '신고했어요') && calls.some((c) => c.rpc === 'tree_note_report' && c.args?.p_id === 2 && c.args?.p_reason === 'harassment') && (await page.locator('.orn').count()) === 3);
		await ctx.close();
	}
	console.log('[트리] 친구 트리');
	{
		const view = { status: 'ok', own: false, owner: '노란자몽', skin: 'pine', open_at: iso(3 * 86400), cookies: 5, today: 1, notes: notes(3, false).map(({ alias, ornament }) => ({ alias, ornament })) };
		const { ctx, page, calls } = await open({ mine: { active: false }, view }, `/t/${TOKEN}`);
		check('★ "노란자몽님의 트리" · 장식 3개', (await has(page, '노란자몽님의 트리')) && (await page.locator('.orn').count()) === 3);
		check('오늘 2통 더', await has(page, '2통 더'));
		await page.getByRole('button', { name: '편지 달기' }).click();
		check('장식 7종 (무료 · 20쿠키)', (await page.getByRole('radio').count()) === 7 && (await page.locator('.o [aria-label="쿠키 20개"]').count()) === 3);
		await page.getByRole('radio', { name: /금종/ }).click();
		await page.getByRole('textbox', { name: '편지' }).fill('메리 크리스마스! 올해 고마웠어');
		await page.getByRole('textbox', { name: /나는 누구인가요/ }).fill('김하늘');
		await page.screenshot({ path: `${OUT}/tree-visit-write.png` });
		await page.getByRole('button', { name: '달기', exact: true }).click();
		check('★ 달기 → 서버에 장식 · 본문', await page.waitForFunction(() => true).then(() => calls.some((c) => c.rpc === 'tree_note_add' && c.args?.p_ornament === 'bell' && c.args?.p_body.includes('메리') && c.args?.p_name === '김하늘')));
		check('달았다는 알림', await has(page, '편지를 달았어요'));
		await ctx.close();
	}
	console.log('[트리] 하루 3통 다 씀');
	{
		const view = { status: 'ok', own: false, owner: '노란자몽', skin: 'pine', open_at: iso(3 * 86400), cookies: 0, today: 3, notes: [] };
		const { ctx, page } = await open({ mine: { active: false }, view }, `/t/${TOKEN}`);
		check('3통 다 달면 달기 단추 대신 안내', (await has(page, '3통을 다 달았어요')) && (await page.getByRole('button', { name: '편지 달기' }).count()) === 0);
		await ctx.close();
	}
	console.log('[트리] 익명편지 탭 = 내 트리');
	{
		const { ctx, page } = await open({ mine: { active: true, opened: false, open_at: iso(3 * 86400), tree: { token: TOKEN, skin: 'pine', notes: notes(3, false) } } }, '/letters');
		check('★ 익명편지 탭을 누르면 트리가 바로', await has(page, '통이 도착했어요'));
		const sw = page.getByRole('link', { name: '익명편지 쓰러가기' });
		check('★ 왼쪽 위 작은 "익명편지 쓰러가기"', (await sw.count()) === 1 && (await sw.boundingBox()).x < 60);
		check('친구 트리 꾸미러 가기 단추 · 링크 붙여 넣기 칸은 없다', (await page.getByRole('link', { name: '다른 친구 트리 꾸미러 가기' }).count()) === 1 && (await page.getByLabel('친구 트리 링크').count()) === 0);
		check('★ 나무 아래 선물 · 장식 흰 테두리 · 눈이 내린다', (await page.locator('.tree .gift').count()) === 5 && (await page.locator('.orn .halo').count()) === 3 && await page.locator('.flakes i').first().evaluate(async (el) => { const y = () => el.getBoundingClientRect().y; const a = y(); await new Promise((r) => setTimeout(r, 300)); return y() !== a; }));
		await page.emulateMedia({ reducedMotion: 'reduce' });
		check('움직임 줄이기면 멈춘 눈', await page.locator('.flakes i').first().evaluate(async (el) => { await new Promise((r) => setTimeout(r, 100)); const y = () => el.getBoundingClientRect().y; const a = y(); await new Promise((r) => setTimeout(r, 300)); return y() === a; }));
		await page.emulateMedia({ reducedMotion: null });
		await page.screenshot({ path: `${OUT}/tree-letters-tab.png` });
		await sw.click();
		await page.waitForURL(/mail=1/);
		check('누르면 편지함 · 다시 트리로 가는 단추', await page.getByRole('link', { name: '내 크리스마스 트리로' }).waitFor({ timeout: 4000 }).then(() => true, () => false));
		await ctx.close();
	}
	console.log('[트리] 트리 ↔ 편지함 이동 (홈으로 튀지 않는다)');
	{
		const { ctx, page } = await open({ mine: { active: true, opened: false, open_at: iso(3 * 86400), tree: { token: TOKEN, skin: 'pine', notes: [] } } }, '/');
		const at = async () => { await page.waitForTimeout(1200); const u = new URL(page.url()); return u.pathname + u.search; };
		const seen = [];
		await page.locator('a.tab', { hasText: '익명편지' }).click(); seen.push(await at());
		await page.getByRole('link', { name: '익명편지 쓰러가기' }).click(); seen.push(await at());
		check('★ "익명편지 쓰러가기" → 편지함에 머문다', seen.join(' ') === '/letters /letters?mail=1' && (await page.getByRole('link', { name: '편지 쓰기' }).count()) === 1, seen.join(' '));
		await page.getByRole('link', { name: '편지 쓰기' }).click(); const write = await at();
		await page.goBack(); const back = await at();
		check('★ 편지 쓰기 → 쓰는 화면, 뒤로 → 편지함', write === '/letters/new' && back === '/letters?mail=1', `${write} ${back}`);
		await page.goBack(); const tree = await at();
		await page.goBack(); const home = await at();
		check('편지함에서 뒤로 → 트리 → 홈', tree === '/letters' && home === '/', `${tree} ${home}`);
		await page.locator('a.tab', { hasText: '익명편지' }).click(); await at();
		await page.getByRole('link', { name: '익명편지 쓰러가기' }).click(); await at();
		await page.getByRole('link', { name: '내 크리스마스 트리로' }).click();
		check('편지함의 "내 트리" → 트리', (await at()) === '/letters' && (await page.getByText('통이 도착했어요').count()) === 1, page.url());
		await page.goto(`${BASE}/letters?take=70`);
		check('★ 이벤트 중에도 편지 알림을 누르면 그 편지가 열린다', await page.waitForURL('**/letters/m/70', { timeout: 6000 }).then(() => true, () => false), page.url());
		await ctx.close();
	}
	console.log('[트리] 편지함 안내는 트리 위에 안 뜬다');
	{
		const { ctx, page } = await open({ mine: { active: true, opened: false, open_at: iso(3 * 86400), tree: { token: TOKEN, skin: 'pine', notes: [] } } }, '/letters?tour');
		const tour = page.getByRole('dialog', { name: '사용법 안내' });
		check('트리에서는 안내 없음', (await has(page, '통이 도착했어요')) && (await tour.count()) === 0);
		await page.goto(`${BASE}/letters?mail=1&tour`);
		check('편지함에 들어가면 안내', await tour.waitFor({ timeout: 8000 }).then(() => true, () => false));
		await ctx.close();
	}
	console.log('[트리] 기간이 아니면 익명편지 탭은 편지함');
	{
		const { ctx, page } = await open({ xmas: false, mine: { active: false } }, '/letters');
		check('트리 대신 편지함', (await page.getByText('통이 도착했어요').count()) === 0 && (await page.getByRole('link', { name: '익명편지 쓰러가기' }).count()) === 0);
		await ctx.close();
	}
	console.log('[트리] 친구 트리 둘러보기');
	{
		const { ctx, page, calls } = await open({ mine: { active: true } }, '/trees');
		const cards = page.locator('.grid .card');
		check('★ 실명 카드 · 한 줄에 둘', await cards.first().waitFor({ timeout: 4000 }).then(() => true, () => false) && (await cards.count()) === 3
			&& (await cards.nth(0).boundingBox()).y === (await cards.nth(1).boundingBox()).y && (await cards.nth(2).boundingBox()).y > (await cards.nth(0).boundingBox()).y);
		check('이름 · 편지 수', (await cards.nth(0).innerText()).includes('김하나') && (await cards.nth(2).innerText()).includes('15통'));
		await page.screenshot({ path: `${OUT}/tree-browse.png`, fullPage: true });
		await page.getByLabel('이름으로 찾기').fill('하나');
		await page.getByLabel('이름으로 찾기').press('Enter');
		await page.waitForTimeout(500);
		check('이름으로 찾기 → 서버에 검색어', calls.some((c) => c.rpc === 'tree_browse' && c.args?.p_q === '하나'));
		await cards.first().click();
		await page.waitForURL(/\/t\//);
		check('누르면 그 트리로', page.url().includes('/t/'));
		await ctx.close();
	}
	console.log('[트리] 손님 (인스타 링크 — 설치 · 로그인 없이)');
	{
		const view = { status: 'ok', own: false, skin: 'pine', open_at: iso(3 * 86400), notes: notes(5, false).map(({ ornament }) => ({ alias: '', ornament })) };
		const { ctx, page, calls } = await open({ guest: true, view }, `/t/${TOKEN}?gate`);
		check('★ 브라우저에서 바로 트리 (설치 화면으로 안 간다)', page.url().includes('/t/') && (await has(page, '친구의 트리')) && (await page.locator('.orn').count()) === 5, page.url());
		check('이름표 · 뒤로 단추 없음', (await page.locator('.orn .who').count()) === 0 && (await page.getByRole('button', { name: '뒤로' }).count()) === 0);
		check('★ 서버에는 tree_view 한 번만', calls.length === 1 && calls[0].rpc === 'tree_view', JSON.stringify(calls.map((c) => c.rpc)));
		await page.screenshot({ path: `${OUT}/tree-guest.png` });
		check('로그인 없이 달린다는 안내', await has(page, '로그인 없이 익명으로'));
		const write = async (text) => { await page.getByRole('textbox', { name: '편지' }).fill(text); await page.getByRole('button', { name: '달기', exact: true }).click(); };
		await page.getByRole('button', { name: '편지 달기' }).click();
		check('★ 손님은 무료 장식 4종만', (await page.getByRole('radio').count()) === 4 && (await page.locator('.o [aria-label^="쿠키"]').count()) === 0);
		await page.getByRole('radio', { name: /양말/ }).click();
		await write('로그인 없이 달아 봤어');
		const invited = await page.getByRole('dialog').getByRole('button', { name: '내 트리도 만들기' }).waitFor({ timeout: 4000 }).then(() => true, () => false);
		const sent = calls.filter((c) => c.rpc === 'tree_note_add_guest');
		check('★ 손님 함수로 달고 "내 트리도 만들기" 창', invited && sent.length === 1 && sent[0].args.p_ornament === 'sock' && sent[0].args.p_name === '' && /^[0-9a-f-]{36}$/.test(sent[0].args.p_guest) && !calls.some((c) => c.rpc === 'tree_note_add'), JSON.stringify(calls));
		await page.waitForTimeout(400);
		await page.screenshot({ path: `${OUT}/tree-guest-sent.png` });
		await page.goBack(); await page.waitForTimeout(500);
		check('창을 뒤로 닫으면 트리에 남고 단추도 가입으로', page.url().includes('/t/') && (await page.getByRole('dialog').count()) === 0 && (await page.getByRole('button', { name: '내 트리도 만들기' }).count()) === 1, page.url());
		await page.getByRole('button', { name: '한 통 더 달기' }).click();
		await write('한 통 더');
		await page.getByRole('dialog').getByRole('button', { name: '내 트리도 만들기' }).click();
		const ids = calls.filter((c) => c.rpc === 'tree_note_add_guest').map((c) => c.args.p_guest);
		check('같은 브라우저는 같은 번호', ids.length === 2 && ids[0] === ids[1], ids.join());
		check('★ 내 트리도 만들기 → 트리용 설치 안내', (await page.waitForURL(/\/install\?tree/, { timeout: 4000 }).then(() => true, () => false)) && (await has(page, '내 크리스마스 트리를 만들어 볼까요')), page.url());
		await page.waitForTimeout(800);
		check('설치 안내에 머문다', page.url().includes('/install?tree'), page.url());
		await page.screenshot({ path: `${OUT}/tree-guest-install.png` });
		await ctx.close();
	}
	{
		const { ctx, page } = await open({ guest: true, add: { status: 'daily_limit' }, view: { status: 'ok', own: false, skin: 'pine', open_at: iso(3 * 86400), notes: [] } }, `/t/${TOKEN}?gate`);
		await page.getByRole('button', { name: '편지 달기' }).click();
		await page.getByRole('textbox', { name: '편지' }).fill('네 번째');
		await page.getByRole('button', { name: '달기', exact: true }).click();
		check('한도면 이유를 알리고 쓴 글은 남는다', (await has(page, '하루 3통까지')) && (await page.getByRole('textbox', { name: '편지' }).inputValue()) === '네 번째');
		await ctx.close();
	}
	{
		const { ctx, page } = await open({ guest: true, view: { status: 'ok', own: false, skin: 'snow', open_at: iso(3 * 86400), notes: [] } }, `/t/${TOKEN}`);
		await page.getByRole('button', { name: '편지 달기' }).click();
		await page.getByRole('textbox', { name: '편지' }).fill('앱에서');
		await page.getByRole('button', { name: '달기', exact: true }).click();
		await page.getByRole('dialog').getByRole('button', { name: '내 트리도 만들기' }).click();
		check('앱인데 로그인 전이면 로그인으로', await page.waitForURL(/\/login/, { timeout: 4000 }).then(() => true, () => false));
		await ctx.close();
	}
	{
		const { ctx, page } = await open({ view: {} }, '/trees?gate');
		check('다른 화면은 그대로 설치 안내', await page.waitForURL(/\/install/, { timeout: 8000 }).then(() => true, () => false), page.url());
		await ctx.close();
	}
	console.log('[트리] 없는 트리');
	{
		const { ctx, page } = await open({ mine: { active: false }, view: { status: 'not_found' } }, `/t/${TOKEN}`);
		check('없는 트리 안내', await has(page, '트리를 찾지 못했어요'));
		await ctx.close();
	}
} finally {
	await browser.close();
	stopProcess(vite);
}
console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
