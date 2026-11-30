// 네트워크 없이 실제 Sheet/ReportPicker를 번들해 선택 동작을 확인하고 캡처한다.
// 미리보기에서만 브라우저 뒤로가기·전환·포커스 트랩 부수 효과를 생략한다.
import assert from 'node:assert/strict';
import { chromium } from 'playwright-core';
import { build } from 'esbuild';
import { compile } from 'svelte/compiler';
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { pathToFileURL } from 'node:url';
const root=resolve('.'), scratch=join(root,'tmp/catfish-event'), out=join(root,'docs/marketing/instagram/catfish-event');
await mkdir(scratch,{recursive:true});
const read=p=>readFile(join(root,p),'utf8');
const styles=[];
async function component(name,source){
  const c=compile(source,{filename:name+'.svelte',generate:'client'});
  styles.push(c.css?.code||'');await writeFile(join(scratch,name+'.mjs'),c.js.code);
}
const reasons=(await read('src/lib/reportReasons.ts')).match(/= (\[[\s\S]*\]);/)[1];
await component('ReportPicker',(await read('src/lib/ui/ReportPicker.svelte')).replace("import { REPORT_REASONS } from '$lib/reportReasons';",`const REPORT_REASONS = ${reasons};`));
let sheet=await read('src/lib/ui/Sheet.svelte');
sheet=sheet.replace(/import \{ focustrap \}[^;]+;/,'const focustrap = () => {};')
  .replace(/import \{ backClose \}[^;]+;/,'const backClose = () => {};')
  .replace(/import \{ depart[^;]+;/,'const depart = x => x; const settle = x => x; const MOTION = {sheet:0}; const motionDuration = () => 0;');
await component('Sheet',sheet);
await component('ReportPreview',`<script>import Sheet from './Sheet.mjs';import ReportPicker from './ReportPicker.mjs';let reason=$state('catfish');let note=$state('');</script><Sheet label="신고하기" onclose={()=>{}}><ReportPicker bind:reason bind:note title="무엇이 문제였나요?" intro="신고하면 자동으로 차단돼요."/><button class="item danger" disabled={!reason}>신고하기</button><button class="item">취소</button></Sheet>`);
await writeFile(join(scratch,'report-entry.mjs'),"import {mount} from 'svelte';import Preview from './ReportPreview.mjs';mount(Preview,{target:document.querySelector('#preview')});");
await build({entryPoints:[join(scratch,'report-entry.mjs')],bundle:true,format:'iife',platform:'browser',conditions:['browser'],outfile:join(scratch,'report-bundle.js')});
let css=await read('src/app.css');
css=css.replace(/url\(['"]?(\.\/lib\/fonts\/[^)'" ]+)['"]?\)/g,(_,p)=>`url('${pathToFileURL(join(root,'src',p)).href}')`);
const wanted=(await readFile(join(root,'node_modules/wanted-sans/fonts/webfonts/variable/complete/woff2/WantedSansVariable.woff2'))).toString('base64');
const html=join(scratch,'report-preview.html');
await writeFile(html,`<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>${css}\n${styles.join('\n')}\n@font-face{font-family:Wanted;src:url(data:font/woff2;base64,${wanted});font-weight:100 1000}body{font-family:Wanted,sans-serif}header{padding:24px;display:flex;justify-content:space-between;font-size:22px;font-weight:750}.backdrop-copy{margin:60px 24px;font-size:17px;color:var(--text-2)}</style><header><span>Landy.</span><span>대화</span></header><p class="backdrop-copy">대화 메뉴 · 신고하기</p><div id="preview"></div><script src="report-bundle.js"></script></html>`);
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
try {
  for(const scheme of ['light','dark']) {
    const page=await browser.newPage({viewport:{width:430,height:932},deviceScaleFactor:2,colorScheme:scheme,reducedMotion:'reduce'});
    const errors=[];page.on('pageerror',e=>errors.push(String(e)));
    await page.goto(pathToFileURL(html).href);
    await page.evaluate(()=>document.fonts.ready);
    const choice=page.getByRole('button',{name:'넷카마 신고',exact:true});
    await choice.waitFor();
    assert.equal(await choice.getAttribute('aria-pressed'),'true');
    await page.getByRole('button',{name:'기타',exact:true}).click();
    assert.equal(await page.locator('.catfish-info').count(),0);
    await choice.click();
    assert.match(await page.locator('.catfish-info').textContent(),/변경권 5개/);
    await page.getByRole('textbox').fill('대화에서 다른 사람인 척하며 속인 내용을 적어 주세요.');
    assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth>innerWidth),false);
    assert.deepEqual(errors,[]);
    await page.getByRole('dialog').screenshot({path:join(out,`report-${scheme}.png`)});
    await page.close();
  }
  console.log('PASS: 실제 신고 컴포넌트 선택·안내·입력·모바일 너비, 라이트/다크 캡처 (오프라인 미리보기)');
} finally {await browser.close()}
