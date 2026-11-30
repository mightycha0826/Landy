// 4:5 이벤트 게시물. 첨부 원본을 그대로 배치하고 앱의 실제 금뱃지를 렌더링한다.
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { compile } from 'svelte/compiler';
import { render } from 'svelte/server';
import { chromium } from 'playwright-core';

const root = resolve(import.meta.dirname, '..');
const out = join(root, 'docs/marketing/instagram/catfish-event');
const scratch = join(root, 'tmp/catfish-event');
await mkdir(scratch, { recursive: true });
const read = p => readFile(join(root, p), 'utf8');
const icons = await read('src/lib/ui/badgeIcons.ts');
const literal = key => icons.match(new RegExp(`export const ${key}: Record<string, string> = ([\\s\\S]*?);`))[1];
let source = (await read('src/lib/ui/Badge.svelte'))
  .replace(/import \{ TIER_NAME[^;]+;/, "const TIER_NAME = {0:'잠김',1:'동',2:'은',3:'금'}; type Tier = 0|1|2|3;")
  .replace(/import \{ BADGE_ICONS[^;]+;/, `const BADGE_ICONS = ${literal('BADGE_ICONS')}; const ENAMEL = ${literal('ENAMEL')}; const SPECIAL_BADGES = new Set(['beta']); const FALLBACK_ICON = '';`)
  .replace(/import \{ PIN_BADGES[^;]+;/, 'const PIN_BADGES = {};');
const compiled = compile(source, { filename: 'Badge.svelte', generate: 'server' });
const modulePath = join(scratch, 'Badge.mjs');
await writeFile(modulePath, compiled.js.code);
const Badge = (await import(pathToFileURL(modulePath).href + `?v=${Date.now()}`)).default;
const badge = (size, id) => render(Badge, { props: { code:'catfish_killer', title:'넷카마 킬러', tier:3, size }, idPrefix:id }).body;
const font = (await readFile(join(root, 'node_modules/wanted-sans/fonts/webfonts/variable/complete/woff2/WantedSansVariable.woff2'))).toString('base64');
const css = `
@font-face{font-family:Wanted;src:url(data:font/woff2;base64,${font});font-weight:100 1000}
*{box-sizing:border-box}html,body{margin:0;background:#171717;font-family:Wanted,sans-serif}body{color:#fff;word-break:keep-all}h1,h2,h3,p{margin:0}
.slide{width:1080px;height:1350px;position:relative;overflow:hidden;background:#000;margin:0 auto}
.brand{position:absolute;top:48px;left:64px;font-size:33px;font-weight:850;letter-spacing:-1px}.brand b{color:#ff2d32}.eyebrow{position:absolute;right:64px;top:58px;font-size:19px;font-weight:700;letter-spacing:3px;color:#aaa}
.reference{position:absolute;top:122px;left:40px;width:1000px;height:auto;display:block}
.lead{position:absolute;top:720px;left:72px;font-size:42px;line-height:1.3;font-weight:750;letter-spacing:-1.7px}.lead em{font-style:normal;color:#ff3c40}
.rule{position:absolute;left:72px;right:72px;top:811px;height:1px;background:#333}
.rewards{position:absolute;left:72px;top:853px;display:flex;flex-direction:column;gap:32px}.reward{display:flex;align-items:center;gap:22px}.reward .number{width:66px;font-weight:800;font-size:70px;line-height:1;color:#ffdc79;letter-spacing:-3px}.reward .name{font-size:31px;line-height:1.35;font-weight:650}.reward .name small{display:block;color:#aaa;font-size:21px;font-weight:450;margin-top:3px}
.hero-badge{position:absolute;right:80px;top:846px;width:278px;text-align:center}.hero-badge .medal{transform:rotate(9deg)}.hero-badge p{font-size:25px;font-weight:750;color:#ffe5a4;margin-top:22px}.hero-badge small{font-size:16px;letter-spacing:4px;color:#bc9250}
.cta{position:absolute;left:72px;right:72px;bottom:94px;padding:23px 10px;background:#ff3036;text-align:center;font-size:29px;font-weight:750;letter-spacing:-.6px}
.fine{position:absolute;bottom:46px;left:60px;right:60px;text-align:center;font-size:18px;color:#999;line-height:1.5}
.guide h1{position:absolute;left:72px;top:170px;font-size:77px;line-height:1.16;letter-spacing:-4px;font-weight:850}.guide h1 em{font-style:normal;color:#ff363d}
.guide-badge{position:absolute;top:177px;right:58px;transform:rotate(8deg)}
.steps{position:absolute;top:492px;left:72px;right:72px}.step{display:flex;gap:30px;padding:32px 0;border-top:1px solid #343434;align-items:flex-start}.step b{font-size:26px;color:#f9cd6a;padding-top:6px;font-weight:600}.step h2{font-size:38px;letter-spacing:-1px;line-height:1.4}.step p{font-size:26px;line-height:1.6;color:#aaa;margin-top:10px}.step em{color:#fff;font-style:normal}
.guide-note{position:absolute;left:72px;right:72px;bottom:130px;border-left:4px solid #ff3b40;padding-left:25px;font-size:25px;line-height:1.65;color:#aaa}.guide-note strong{color:#eee;font-weight:650}
${compiled.css.code}`;
const top = `<div class="brand">Landy<b>.</b></div><div class="eyebrow">사칭 신고 이벤트</div>`;
const markup = `<!doctype html><html lang="ko"><head><meta charset="utf-8"><title>넷카마를 찾아라 · Landy</title><style>${css}</style></head><body>
<section class="slide cover">${top}
<img class="reference" src="reference.png" alt="넷카마를 찾아라 — 눈을 가린 세 픽셀 캐릭터">
<h1 class="lead">사칭 신고하고, <em>보상 받아 가자.</em></h1><div class="rule"></div>
<div class="rewards"><div class="reward"><span class="number">5</span><div class="name">최대 채팅방 5개<small>동시에 더 많은 대화를</small></div></div><div class="reward"><span class="number">5</span><div class="name">랜덤 닉네임 변경권<small>변경권 5개 지급</small></div></div><div class="reward"><span class="number">1</span><div class="name">넷카마 킬러 금뱃지<small>내 프로필에 달아 봐</small></div></div></div>
<div class="hero-badge">${badge(250,'cover')}<p>넷카마 킬러</p><small>GOLD BADGE</small></div>
<p class="cta">대화 메뉴 · 신고하기 · 넷카마 신고</p><p class="fine">운영진이 사칭 사실을 확인한 신고자에게 지급 · 계정당 1회</p></section>
<section class="slide guide">${top}<h1>의심된다면,<br><em>신고로 알려 줘.</em></h1><div class="guide-badge">${badge(230,'guide')}</div>
<div class="steps"><article class="step"><b>01</b><div><h2>대화 메뉴에서 ‘신고하기’</h2><p>신고하면 상대는 자동으로 차단돼.</p></div></article><article class="step"><b>02</b><div><h2>‘넷카마 신고’를 선택해 줘</h2><p>다른 사람인 척하며 속인 내용을<br>운영진에게 남겨 줘.</p></div></article><article class="step"><b>03</b><div><h2>운영진 확인 후 보상 지급</h2><p><em>최대 채팅방 5개 · 변경권 5개<br>넷카마 킬러 금뱃지 1개</em></p></div></article></div>
<p class="guide-note"><strong>사칭 사실은 운영진이 확인해.</strong><br>외모나 말투만으로 단정하지 말아 줘.<br>신고 내용과 상대 정보는 공개하지 말아 줘.</p><p class="fine">보상은 계정당 1회 · 허위 신고는 보상 대상에서 제외돼.</p></section>
</body></html>`;
const htmlPath = join(out, 'event.html');
await writeFile(htmlPath, markup);
const browser = await chromium.launch({executablePath:process.env.CHROMIUM_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
try {
  const page = await browser.newPage({viewport:{width:1080,height:1350},deviceScaleFactor:1});
  await page.goto(pathToFileURL(htmlPath).href);
  await page.evaluate(()=>document.fonts.ready);
  const slides=page.locator('.slide');
  for (let i=0;i<2;i++) {
    await slides.nth(i).scrollIntoViewIfNeeded();
    await page.waitForTimeout(250);
    await slides.nth(i).screenshot({path:join(out,`${String(i+1).padStart(2,'0')}.png`),animations:'disabled'});
  }
  await page.locator('.cover .hero-badge .medal').screenshot({path:join(out,'gold-badge.png'),omitBackground:true});
  const checks=await page.evaluate(()=>[...document.querySelectorAll('.slide')].map(s=>{const b=s.getBoundingClientRect();return {width:b.width,height:b.height,overflow:[...s.querySelectorAll('h1,h2,p,.rewards,.cta')].filter(e=>{const r=e.getBoundingClientRect();return r.left<b.left||r.right>b.right||r.bottom>b.bottom||e.scrollWidth>e.clientWidth+2;}).map(e=>e.textContent)}}));
  if(checks.some(c=>c.width!==1080||c.height!==1350||c.overflow.length))throw new Error(JSON.stringify(checks));
  await writeFile(join(out,'validation.json'),JSON.stringify(checks,null,2));
} finally {await browser.close()}
console.log(out);
