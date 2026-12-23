/**
 * 크리스마스 이벤트 인스타그램 캐러셀 (5장 · 1080×1350) — 트리 · 장식 · 테두리 · 쿠키는 앱 컴포넌트를 그대로 그린다.
 *   node scripts/generate-christmas-instagram.mjs [출력 폴더]
 */
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { chromium } from 'playwright-core';
import { createServer } from 'vite';
import { svelte } from '@sveltejs/vite-plugin-svelte';
import { CHROME } from './e2e/_env.mjs';

const root = resolve(import.meta.dirname, '..');
const out = resolve(process.argv[2] ?? join(root, 'docs/marketing/instagram/png/07-크리스마스'));
await mkdir(out, { recursive: true });

// ── 앱 컴포넌트를 HTML 로 (스타일은 컴포넌트 안에 넣어 받는다) ──
const vite = await createServer({
	root, configFile: false, logLevel: 'error', appType: 'custom', cacheDir: join(root, 'node_modules/.vite-instagram'),
	server: { middlewareMode: true, hmr: false, ws: false, watch: null }, optimizeDeps: { noDiscovery: true },
	resolve: { alias: { $lib: join(root, 'src/lib') } },
	plugins: [svelte({ configFile: false, emitCss: false, compilerOptions: { css: 'injected' } })]
});
const { render } = await vite.ssrLoadModule('svelte/server');
const heads = new Set();
const draw = async (file, props) => {
	const { default: C } = await vite.ssrLoadModule(`/src/lib/${file}.svelte`);
	const r = render(C, { props });
	heads.add(r.head);
	return r.body;
};
const NAMES = ['말랑수달', '새벽펭귄', '노란자몽', '하얀고래', '느긋한곰', '파란여우', '초록토끼', '졸린판다', '보라문어', '붉은참새', '까만고양이', '푸른사슴'];
const KINDS = ['ball', 'star', 'glass', 'bell', 'gift', 'candy', 'glass', 'sock', 'ball', 'star', 'bell', 'gift'];
const notes = (n) => Array.from({ length: n }, (_, i) => ({ id: i, alias: NAMES[i], ornament: KINDS[i], at: '', body: null }));
const tree = (skin, n, small = false) => draw('ui/XmasTree', { skin, notes: notes(n), small });
const orn = (code, size) => draw('ui/Ornament', { code, size, outline: true });
const cookie = (n, size) => draw('xmas/CookieAmount', { n, size });
const face = (name, frame) => draw('ui/Avatar', { name, frame, size: 190 });

// ── 다섯 장을 가로지르는 금빛 줄 — 넘기는 자리마다 장식이 반씩 걸린다 ──
const W = 1080, SAG = 92, PIN = 16;
const garland = async (i) => {
	const at = (x) => { const t = (((x - 270) % 540) + 540) % 540 / 540; return PIN + 4 * SAG * t * (1 - t); };
	const pts = Array.from({ length: 109 }, (_, k) => `${k * 10} ${at(i * W + k * 10).toFixed(1)}`);
	const hang = [['candy', 0], ['ball', 540], ['bell', 1080], ['star', 1620], ['gift', 2160], ['glass', 2700], ['sock', 3240], ['ball', 3780], ['star', 4320], ['bell', 4860], ['candy', 5400]];
	let h = '';
	for (const [code, x] of hang) if (x >= i * W && x <= (i + 1) * W) h += `<span class="hang" style="left:${x - i * W}px;top:${at(x) - 8}px">${await orn(code, 104)}</span>`;
	return `<svg class="line" viewBox="0 0 1080 200" aria-hidden="true"><path d="M${pts.join('L')}" fill="none" stroke="#e8b84a" stroke-width="7"/></svg>${h}`;
};
const snow = (n) => Array.from({ length: n }, (_, i) => `<i class="fl" style="left:${(i * 397 + 60) % 1060}px;top:${690 + ((i * 613) % 640)}px;width:${8 + (i % 3) * 5}px;height:${8 + (i % 3) * 5}px"></i>`).join('');

const slides = [
	`<section class="slide night">${snow(34)}
		<h1 class="cover-h">내 트리에<br>편지를 달아줘</h1>
		<p class="cover-p">익명으로 달고, 크리스마스에 열어 봐</p>
		<div class="art big" style="--z:2.28">${await tree('night', 12)}</div></section>`,
	`<section class="slide cream">
		<h1>트리 하나 고르고,<br>링크만 보내</h1>
		<p>링크만 열면 로그인 없이도 트리가 보여.<br>편지는 Landy에 가입한 친구가 익명으로 달아.</p>
		<div class="bands"><div class="b1" style="--z:.94">${await tree('snow', 4, true)}</div><div class="b2" style="--z:.94">${await tree('pine', 7, true)}</div><div class="b3" style="--z:.94">${await tree('night', 10, true)}</div></div></section>`,
	`<section class="slide red">
		<h1>12월 25일 0시,<br>전부 열려</h1>
		<p>그전까지는 장식만 보여.<br>뭐라고 썼는지는 크리스마스에 확인해.</p>
		<div class="letter"><span class="seal">${await orn('star', 190)}</span><p class="from">익명 · 말랑수달</p><p class="body">발표할 때 떨린다더니<br>제일 잘하더라.<br>내년에도 같은 반이면 좋겠다.<br>메리 크리스마스!</p></div></section>`,
	`<section class="slide blue">
		<h1>미션 하나에<br>쿠키 100개</h1>
		<p>오늘의 미션 세 개를 다 하면 20개 더.<br>모은 쿠키로 겨울 한정 꾸미기를 사.</p>
		<div class="cookie">${await cookie('', 580)}</div>
		<div class="shop">${(await Promise.all([['푸른사슴', 'fr_snowflake', '눈송이 테두리', 100], ['노란자몽', 'fr_ribbon', '리본 테두리', 120], ['초록토끼', 'fr_santa', '산타 모자', 150]].map(async ([n, f, t, p]) => `<div>${await face(n, f)}<b>${t}</b><span>${await cookie(p, 42)}</span></div>`))).join('')}</div></section>`,
	`<section class="slide night end">${snow(30)}
		<h1>빈 트리로<br>크리스마스 맞을래?</h1>
		<p>Landy 앱의 익명편지 탭에서 트리를 만들어.<br>12월 31일까지, 충남삼성고 학생이면 누구나.</p>
		<div class="art big" style="--z:1.42">${await tree('night', 0)}</div></section>`
];
for (let i = 0; i < slides.length; i++) slides[i] = slides[i].replace('</section>', `${await garland(i)}</section>`);
await vite.close();

const b64 = async (f) => (await readFile(join(root, f))).toString('base64');
const css = `
@font-face{font-family:Chab;src:url(data:font/woff2;base64,${await b64('src/lib/fonts/LOTTERIACHAB.woff2')})}
@font-face{font-family:Wanted;src:url(data:font/woff2;base64,${await b64('node_modules/wanted-sans/fonts/webfonts/variable/complete/woff2/WantedSansVariable.woff2')});font-weight:100 1000}
*{box-sizing:border-box}body{margin:0;font-family:Wanted,sans-serif;word-break:keep-all}h1,p{margin:0}
.slide{position:relative;width:1080px;height:1350px;overflow:hidden;color:#1d2647}
.slide>h1{position:absolute;left:76px;top:262px;font:400 112px/1.12 Chab}
.slide>p{position:absolute;left:80px;top:544px;font-size:41px;font-weight:560;line-height:1.48;letter-spacing:-.8px}
.night{background:#1d2647;color:#fff}.cream{background:#f3eee2}.red{background:#c8392f;color:#fff}.blue{background:#e5eef7}
.line{position:absolute;left:0;top:0;width:1080px;height:200px;z-index:3}
.hang{position:absolute;z-index:4;width:104px;height:104px;margin-left:-52px;filter:drop-shadow(0 4px 5px rgb(0 0 0/.2))}
.fl{position:absolute;border-radius:50%;background:#fff;opacity:.85}
.art .tree{zoom:var(--z);width:380px;max-width:none;border-radius:0;background:none!important}.tree .flakes{display:none!important}
.art.big{position:absolute;left:50%;transform:translateX(-50%)}
.slide>.cover-h{left:0;right:0;text-align:center;top:196px;font-size:136px}.slide>.cover-p{left:0;right:0;text-align:center;top:506px;font-size:44px}
.slide:first-child .big{top:548px;--z:1.66!important}.slide:first-child .who{display:none}.slide:first-child .orn{scale:1.32}.bands .orn svg{width:36px;height:36px}
.bands{position:absolute;inset:740px 0 0;display:grid;grid-template-columns:repeat(3,1fr)}.bands>div{display:grid;place-items:center}.bands .tree{zoom:var(--z);width:380px;border-radius:0}
.b1{background:#e5eef7}.b2{background:#f3eee2}.b3{background:#1d2647}
.letter{position:absolute;left:110px;right:110px;top:800px;height:640px;background:#fffaf0;color:#2b2420;border-radius:18px 18px 0 0;padding:110px 80px;transform:rotate(-2.5deg);box-shadow:0 18px 50px rgb(80 10 5/.35)}
.seal{position:absolute;right:56px;top:-92px;transform:rotate(12deg)}.from{font-size:36px;font-weight:700;color:#a52d24}.body{margin-top:26px!important;font-size:47px;font-weight:560;line-height:1.52}
.cookie{position:absolute;right:-210px;top:190px;transform:rotate(-78deg)}.cookie .num{display:none}
.shop{position:absolute;left:60px;right:60px;top:880px;display:grid;grid-template-columns:repeat(3,1fr);text-align:center}.shop>div{display:grid;justify-items:center}.shop b{margin-top:46px;font-size:40px;font-weight:750}.shop span .ck{margin-top:12px;font-size:42px;font-weight:700}
.slide.end>h1{font-size:106px}.end .big{top:668px}
`;
const html = `<!doctype html><html lang="ko"><head><meta charset="utf-8"><title>Landy 크리스마스</title>${[...heads].join('')}<style>${css}</style></head><body>${slides.join('')}</body></html>`;
await writeFile(join(process.env.TEMP ?? '/tmp', 'landy-christmas-instagram.html'), html);

const browser = await chromium.launch({ executablePath: CHROME });
try {
	const page = await browser.newPage({ viewport: { width: 1080, height: 1350 }, reducedMotion: 'reduce' });
	await page.setContent(html);
	await page.evaluate(() => document.fonts.ready);
	// 글자가 장 밖으로 나가거나 제목 · 설명끼리 겹치면 멈춘다
	const bad = await page.evaluate(() => [...document.querySelectorAll('.slide')].flatMap((s, i) => {
		const box = (e) => { const r = document.createRange(); r.selectNodeContents(e); return r.getBoundingClientRect(); };
		const b = s.getBoundingClientRect(), h = box(s.querySelector(':scope>h1')), p = box(s.querySelector(':scope>p'));
		return [h, p].some((r) => r.left < b.left + 50 || r.right > b.right - 50) || h.bottom > p.top + 12 || !document.fonts.check('100px Chab') ? [i + 1] : [];
	}));
	if (bad.length) console.error('글자 배치 확인:', bad);
	for (let i = 0; i < slides.length; i++) await page.locator('.slide').nth(i).screenshot({ path: join(out, `0${i + 1}.png`) });
	await page.setViewportSize({ width: 2700, height: 675 });
	await page.addStyleTag({ content: 'body{display:flex;zoom:.5}.slide{flex:none}' });
	await page.screenshot({ path: join(process.env.TEMP ?? '/tmp', 'landy-christmas-strip.png') });
	if (bad.length) process.exitCode = 1;
} finally { await browser.close(); }
process.exit(); // vite 가 남긴 핸들 때문에 저절로 끝나지 않을 때가 있다
