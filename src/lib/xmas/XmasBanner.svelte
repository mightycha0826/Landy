<script lang="ts">
	/**
	 * 크리스마스 홈 배너 (Phase 110 · 114) — 채팅 홈 맨 위, 저절로 넘어가는 슬라이드: 오늘의 미션 · 내 트리 · 친구 트리 꾸미기 · 쿠키 상점.
	 * 미션 슬라이드를 누르면 미션 창. 손으로 넘기면 잠시 멈춘다. 동작 줄이기면 저절로 넘기지 않는다.
	 * (예전엔 프로필의 한 줄 — Phase 121 에서 홈으로)
	 * 미션은 날마다 3개(한국 날짜), 하나 10쿠키 · 셋 다 하면 +20. 트리 공개 날 출석 +100, 기간에 가입하면 +50.
	 * 프로필을 열 때 한 번만 묻고(my_missions), 받기는 그 대답으로 이 자리에서 고친다 — 다시 묻지 않는다.
	 * 묻지 못했거나(DB 가 Phase 110 전 등) 기간이 아니면 줄 자체를 그리지 않는다.
	 * 개발자 서버에서는 미리 보기로 묻는다 (Phase 119) — 관리자 · 개발자는 시작 전에도 보이고 "미리 보기" 표시.
	 */
	import Sheet from '$lib/ui/Sheet.svelte';
	import CookieAmount from './CookieAmount.svelte';
	import { onDestroy } from 'svelte';
	import { reducedMotion } from '$lib/motion';
	import { S } from '$lib/state.svelte';
	import { dDay, xmasActive } from '$lib/tree';
	import { rpc } from '$lib/rpc';
	import { errMsg, toast } from '$lib/state.svelte';
	import { DEV_SERVER } from '$lib/devServer';

	type Mission = { code: string; title: string; desc: string; target: number; reward: number; progress: number; claimed: boolean };
	type Reward = { reward: number; claimed: boolean };
	type Missions = { active: boolean; preview?: boolean; cookies: number; missions?: Mission[]; bonus?: Reward; attend?: Reward | null; signup?: Reward | null };
	type Claim = { status: 'ok' | 'already' | 'not_done' | 'closed' | 'not_eligible' | 'bad_code'; reward?: number; cookies?: number };

	let m = $state<Missions | null>(null);
	let open = $state(false);
	let busy = $state<string | null>(null);

	// 한 번만 묻는다 — xmasActive() 는 시계(S.now)를 읽어서 매초 이 effect 를 다시 돌린다
	let asked = false;
	$effect(() => {
		if (asked || !xmasActive()) return;
		asked = true;
		rpc<Missions>('my_missions', DEV_SERVER ? { p_preview: true } : undefined)
			.then((d) => (m = d))
			.catch(() => {});
	});

	const list = $derived(m?.missions ?? []);
	const done = $derived(list.filter((x) => x.progress >= x.target).length);
	const allDone = $derived(list.length > 0 && done === list.length);
	/** 받을 수 있는데 안 받은 보상이 있나 — 줄에 점 */
	const ready = $derived(
		!!m && (list.some((x) => x.progress >= x.target && !x.claimed) || (allDone && !m.bonus?.claimed) || (!!m.attend && !m.attend.claimed) || (!!m.signup && !m.signup.claimed))
	);

	async function claim(code: string) {
		if (!m || busy) return;
		busy = code;
		try {
			const r = await rpc<Claim>('mission_claim', DEV_SERVER ? { p_code: code, p_preview: true } : { p_code: code });
			if (r.status === 'ok' || r.status === 'already') {
				if (code === 'all' && m.bonus) m.bonus.claimed = true;
				else if (code === 'attend' && m.attend) m.attend.claimed = true;
				else if (code === 'signup' && m.signup) m.signup.claimed = true;
				else {
					const x = list.find((y) => y.code === code);
					if (x) x.claimed = true;
				}
				if (r.cookies != null) m.cookies = r.cookies;
				if (r.status === 'ok') toast(`쿠키를 ${r.reward}개 받았어요`);
			} else if (r.status === 'closed') {
				m.active = false;
				open = false;
				toast('크리스마스 이벤트가 끝났어요');
			} else toast(r.status === 'not_done' ? '아직 미션을 다 하지 않았어요' : r.status === 'not_eligible' ? '지금은 보상을 받을 수 없어요' : '다시 시도해 주세요');
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = null;
		}
	}

	// 슬라이드 — 넓이 하나씩 넘긴다. 손을 대면 8초 쉰다
	let track = $state<HTMLDivElement | null>(null);
	let at = $state(0);
	let rest = 0;
	const SLIDES = 4;
	const timer = setInterval(() => {
		if (!track || reducedMotion() || Date.now() < rest || open) return;
		const next = (at + 1) % SLIDES;
		track.scrollTo({ left: next * track.clientWidth, behavior: 'smooth' });
	}, 4500);
	onDestroy(() => clearInterval(timer));
	const onScroll = () => {
		if (track) at = Math.round(track.scrollLeft / Math.max(1, track.clientWidth));
	};
	const hold = () => (rest = Date.now() + 8000);
	const days = $derived(S.settings?.xmas_open_at ? dDay(S.settings.xmas_open_at, S.now) : 0);
</script>

{#snippet take(code: string, r: Reward, can: boolean)}
	{#if r.claimed}
		<span class="got">받음</span>
	{:else}
		<button class="take" onclick={() => claim(code)} disabled={!can || !!busy} aria-busy={busy === code}><CookieAmount n={`+${r.reward}`} size={14} /></button>
	{/if}
{/snippet}

{#if m?.active || xmasActive()}
	<section class="xb" aria-label="크리스마스">
		<div class="track" role="group" aria-label="크리스마스 소식" bind:this={track} onscroll={onScroll} ontouchstart={hold} onpointerdown={hold}>
			<button class="slide s-mission" onclick={() => m && (open = true)} disabled={!m}>
				<span class="txt">
					<span class="k">오늘의 미션{#if m?.preview}<span class="pv">미리 보기</span>{/if}</span>
					<span class="h">{#if m}<span class="num">{done}/{list.length}</span> 완료{#if ready}<span class="dot" aria-label="받을 보상 있음"></span>{/if}{:else}불러오는 중{/if}</span>
					<span class="s">{#if m}<CookieAmount n={m.cookies} size={15} /> 모았어요{:else}&nbsp;{/if}</span>
				</span>
				<svg class="art" viewBox="0 0 64 64" aria-hidden="true"><circle cx="32" cy="32" r="24" fill="#ffffff" opacity="0.12" /><path d="M32 12l5.4 11 12.1 1.8-8.8 8.5 2.1 12L32 39.6l-10.8 5.7 2.1-12-8.8-8.5 12.1-1.8z" fill="#ffd24d" stroke="#c9921c" stroke-width="1.5" stroke-linejoin="round" /></svg>
			</button>
			<a class="slide s-tree" href="/letters">
				<span class="txt">
					<span class="k">내 트리</span>
					<span class="h">크리스마스까지 <span class="num">{days === 0 ? 'D-DAY' : `D-${days}`}</span></span>
					<span class="s">친구들이 단 편지는 12월 25일에 열려요</span>
				</span>
				<svg class="art" viewBox="0 0 64 64" aria-hidden="true"><path d="M32 8l11 15h-6l10 13h-6l10 13H13l10-13h-6l10-13h-6z" fill="#3fae6b" /><path d="M13 49c8 3 30 3 38 0" stroke="#fff" stroke-width="3" stroke-linecap="round" fill="none" /><rect x="28" y="49" width="8" height="8" rx="1.5" fill="#7a4a2a" /><circle cx="27" cy="30" r="2.4" fill="#ff6b7a" /><circle cx="38" cy="38" r="2.4" fill="#ffd24d" /><circle cx="30" cy="43" r="2.4" fill="#7fd8ff" /></svg>
			</a>
			<a class="slide s-friends" href="/trees">
				<span class="txt">
					<span class="k">친구 트리 꾸미기</span>
					<span class="h">친구 트리에 편지 달기</span>
					<span class="s">익명으로 달려요 · 한 트리에 하루 3통</span>
				</span>
				<svg class="art" viewBox="0 0 64 64" aria-hidden="true"><rect x="12" y="22" width="40" height="28" rx="4" fill="#fff" opacity="0.92" /><path d="M13 24l19 14 19-14" stroke="#c8243a" stroke-width="2.6" fill="none" stroke-linejoin="round" /><path d="M32 18c-3-6-10-6-8-1M32 18c3-6 10-6 8-1" stroke="#ffd24d" stroke-width="2.4" fill="none" stroke-linecap="round" /></svg>
			</a>
			<a class="slide s-shop" href="/shop">
				<span class="txt">
					<span class="k">쿠키 상점</span>
					<span class="h">배경화면 · 테두리 · 칭호</span>
					<span class="s">1월 1일까지만 팔아요</span>
				</span>
				<svg class="art" viewBox="0 0 64 64" aria-hidden="true"><circle cx="32" cy="34" r="20" fill="#d99a4e" /><path d="M51.5 30A20 20 0 1 1 36 14.4a6 6 0 0 0 7 7 6 6 0 0 0 8.5 8.6z" fill="#e8b46a" /><circle cx="25" cy="30" r="3" fill="#5b3216" /><circle cx="35" cy="38" r="3.2" fill="#5b3216" /><circle cx="26" cy="43" r="2.6" fill="#5b3216" /><circle cx="40" cy="27" r="2.2" fill="#5b3216" /></svg>
			</a>
		</div>
		<div class="dots" aria-hidden="true">
			{#each Array(SLIDES) as _, i (i)}<i class:on={at === i}></i>{/each}
		</div>
	</section>
{/if}

{#if open && m}
	<Sheet onclose={() => (open = false)} label="오늘의 미션">
		<div class="body">
			<p class="kicker">TODAY'S MISSION</p>
			<h2>오늘의 크리스마스 미션</h2>
			{#if m.preview}<p class="pv-note">이벤트 시작 전 미리 보기예요 (운영진에게만). 받은 쿠키는 진짜로 쌓여요.</p>{/if}
			<p class="muted have">미션은 매일 자정에 바뀌어요 · 가진 쿠키 <CookieAmount n={m.cookies} size={15} /></p>
			<ul class="list">
				{#each list as x (x.code)}
					<li>
						<span class="mid">
							<span class="t">{x.title}</span>
							<span class="d">{x.desc}</span>
							<span class="bar" aria-hidden="true"><i style:width="{Math.min(100, (x.progress / x.target) * 100)}%"></i></span>
						</span>
						<span class="side">
							<span class="p num">{x.progress}/{x.target}</span>
							{@render take(x.code, x, x.progress >= x.target)}
						</span>
					</li>
				{/each}
				{#if m.bonus}
					<li class="extra">
						<span class="mid"><span class="t">세 개 모두 완료</span><span class="d">오늘 미션을 다 하면 보너스</span></span>
						<span class="side">{@render take('all', m.bonus, allDone)}</span>
					</li>
				{/if}
				{#if m.attend}
					<li class="extra">
						<span class="mid"><span class="t">크리스마스 출석</span><span class="d">트리가 열리는 날 들어오면</span></span>
						<span class="side">{@render take('attend', m.attend, true)}</span>
					</li>
				{/if}
				{#if m.signup}
					<li class="extra">
						<span class="mid"><span class="t">가입 선물</span><span class="d">크리스마스 기간에 처음 온 친구에게</span></span>
						<span class="side">{@render take('signup', m.signup, true)}</span>
					</li>
				{/if}
			</ul>
		</div>
	</Sheet>
{/if}

<style>
	.xb {
		margin: 2px 0 4px;
	}
	.track {
		display: flex;
		overflow-x: auto;
		scroll-snap-type: x mandatory;
		scrollbar-width: none;
		border-radius: 22px;
	}
	.track::-webkit-scrollbar {
		display: none;
	}
	.slide {
		position: relative;
		display: flex;
		flex: 0 0 100%;
		align-items: center;
		gap: 12px;
		min-height: 104px;
		padding: 16px 18px;
		scroll-snap-align: start;
		overflow: hidden;
		color: #fff;
		text-align: left;
	}
	.slide::before {
		content: '';
		position: absolute;
		inset: 0;
		background:
			radial-gradient(circle, rgb(255 255 255 / 0.5) 1px, transparent 1.6px) 0 0 / 34px 34px,
			radial-gradient(circle, rgb(255 255 255 / 0.35) 0.8px, transparent 1.3px) 17px 12px / 34px 34px;
		pointer-events: none;
	}
	.s-mission {
		background: linear-gradient(135deg, #c8243a, #7d0f1f);
	}
	.s-tree {
		background: linear-gradient(135deg, #0d1b3e, #22346b);
	}
	.s-friends {
		background: linear-gradient(135deg, #1f7a4a, #0f4a2b);
	}
	.s-shop {
		background: linear-gradient(135deg, #8a5a2b, #4a2c12);
	}
	.txt {
		position: relative;
		display: flex;
		flex: 1;
		flex-direction: column;
		gap: 3px;
		min-width: 0;
	}
	.k {
		font-size: 12px;
		font-weight: 800;
		letter-spacing: 0.04em;
		opacity: 0.85;
	}
	.h {
		font-size: 19px;
		font-weight: 750;
		letter-spacing: -0.02em;
	}
	.s {
		display: flex;
		align-items: center;
		gap: 4px;
		font-size: 13px;
		opacity: 0.85;
	}
	.art {
		position: relative;
		flex: none;
		width: 64px;
		height: 64px;
	}
	.dots {
		display: flex;
		justify-content: center;
		gap: 5px;
		margin-top: 8px;
	}
	.dots i {
		width: 6px;
		height: 6px;
		border-radius: 3px;
		background: var(--line);
		transition: width 0.25s;
	}
	.dots i.on {
		width: 16px;
		background: var(--xm-red);
	}
	.s-mission .dot {
		background: #ffd24d;
	}
	.kicker {
		margin: 0;
		color: var(--xm-red);
		font-size: 12px;
		font-weight: 800;
		letter-spacing: 0.14em;
	}
	.have {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: 4px;
	}
	.dot {
		display: inline-block;
		width: 7px;
		height: 7px;
		margin-left: 6px;
		border-radius: 50%;
		background: var(--danger, #e5484d);
		vertical-align: 2px;
	}
	.pv {
		margin-left: 6px;
		padding: 1px 6px;
		border-radius: 6px;
		background: rgb(255 255 255 / 0.2);
		color: inherit;
		font-size: 11px;
		font-weight: 700;
		vertical-align: 2px;
	}
	.pv-note {
		margin: 0;
		padding: 8px 12px;
		border-radius: 10px;
		background: var(--row);
		color: var(--text-2);
		font-size: 13px;
	}
	.body {
		display: flex;
		flex-direction: column;
		gap: 8px;
		padding: 16px var(--pad) 8px;
	}
	h2 {
		margin: 0;
		font-size: 20px;
		font-weight: 650;
		letter-spacing: -0.03em;
	}
	.muted {
		margin: 0;
		font-size: 14px;
	}
	.list {
		display: flex;
		flex-direction: column;
		gap: 8px;
		margin: 6px 0 0;
		padding: 0;
		list-style: none;
	}
	li {
		display: flex;
		align-items: center;
		gap: 12px;
		padding: 12px 14px;
		border-radius: 14px;
		background: var(--row);
	}
	.mid {
		display: flex;
		flex: 1;
		flex-direction: column;
		gap: 3px;
		min-width: 0;
	}
	.t {
		font-size: 15px;
		font-weight: 650;
	}
	.d {
		font-size: 13px;
		color: var(--text-2);
	}
	.bar {
		height: 5px;
		margin-top: 4px;
		border-radius: 3px;
		background: var(--line);
		overflow: hidden;
	}
	.bar i {
		display: block;
		height: 100%;
		background: var(--xm-green);
	}
	.side {
		display: flex;
		flex: none;
		flex-direction: column;
		align-items: flex-end;
		gap: 6px;
	}
	.p {
		font-size: 12px;
		color: var(--text-2);
	}
	.take {
		min-width: 56px;
		height: 32px;
		padding: 0 12px;
		border-radius: 16px;
		background: var(--xm-green);
		color: #fff;
		font-size: 14px;
		font-weight: 700;
	}
	.take:disabled {
		background: var(--line);
		color: var(--text-2);
	}
	.got {
		font-size: 13px;
		font-weight: 650;
		color: var(--text-2);
	}
</style>
