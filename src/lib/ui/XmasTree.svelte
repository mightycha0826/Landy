<script lang="ts">
	/**
	 * 크리스마스 트리 (Phase 113 · 납작한 그림으로 다시) — 바탕 한 색 위에 초록 세 층(아래로 볼록한 물결 끝) · 금빛 줄과 구슬 · 별 · 줄기 · 아래에 선물 상자. 눈이 내린다(작은 카드는 빼고).
	 * 모양(skin): pine 크림 바탕 · snow 가지 끝에 눈 · night 밤 바탕에 별.
	 * 편지 하나가 장식 하나 — 한 쪽에 12개, 넘으면 쪽 넘기기. 장식 아래에 보낸 사람의 익명 이름. onpick 이면 장식을 누른다.
	 * small — 둘러보기 카드용 (이름 없이 작게).
	 */
	import Ornament from './Ornament.svelte';
	import type { Note, Skin } from '$lib/tree';

	let { skin, notes = [], onpick, small = false }: { skin: Skin; notes?: Note[]; onpick?: (n: Note) => void; small?: boolean } = $props();

	const uid = $props.id();
	const PER = 12;
	const SLOTS = [
		[150, 98], [126, 132], [176, 130],
		[108, 184], [152, 178], [196, 186],
		[88, 252], [128, 240], [174, 242], [214, 254],
		[118, 292], [184, 294]
	];
	let pageNo = $state(0);
	const pages = $derived(Math.max(1, Math.ceil(notes.length / PER)));
	$effect(() => {
		pageNo = pages - 1; // 새 편지가 오면 마지막 쪽(가장 새 장식)부터
	});
	const shown = $derived(notes.slice(pageNo * PER, pageNo * PER + PER));

	// 납작한 그림 — 바탕 한 색 · 초록 세 층 · 금빛 줄 · 별 · 줄기. 모양(skin)은 바탕 · 가지 끝만 다르다
	const BG = { pine: '#f3eee2', snow: '#e5eef7', night: '#1d2647' } as const;
	const LEAF = '#2f6f3e';
	const SHADE = '#24572f';
	const GOLD = '#e8b84a';

	// 층 [꼭대기, 아랫단, 반폭] — 아랫단은 아래로 볼록한 물결
	const TIERS = [
		[50, 152, 66],
		[100, 234, 100],
		[166, 318, 132]
	];
	const N = [4, 5, 6];
	const FLAT = 0.62; // 혹 높이 = 폭의 이만큼 (납작한 타원)
	// 층 모양 = 옆선 둘 + 아래 동그란 혹 n 개(살짝 겹친 원). 옆선은 맨 끝 원에 접선으로 닿아 모서리가 둥글다
	function outline([top, bot, half]: number[], n: number) {
		const r = (2 * half) / (2 + 1.6 * (n - 1));
		const s = 1.6 * r;
		const cy = bot - r * FLAT;
		const cx = (i: number) => 150 - half + r + s * i;
		// 타원은 세로로 1/FLAT 늘린 원으로 계산하고 되돌린다 (접선 · 만나는 점은 늘려도 그대로)
		const back = (y: number) => cy + (y - cy) * FLAT;
		const top2 = cy - (cy - top) / FLAT;
		const dip = back(cy + Math.sqrt(r * r - (s / 2) ** 2)); // 혹 사이 오목한 자리
		// 꼭대기에서 맨 왼쪽 원에 그은 바깥 접선의 닿는 점
		const dx = cx(0) - 150, dy = cy - top2, d = Math.hypot(dx, dy), len = Math.sqrt(d * d - r * r);
		const th = Math.atan2(dy, dx) + Math.asin(r / d);
		const T = [150 + len * Math.cos(th), back(top2 + len * Math.sin(th))];
		const pts = [T, ...Array.from({ length: n - 1 }, (_, i) => [cx(i) + s / 2, dip]), [300 - T[0], T[1]]];
		let bottom = '';
		for (let i = 0; i < n; i++) {
			const [x0, y0] = pts[i], [x1, y1] = pts[i + 1];
			const a0 = Math.atan2((y0 - cy) / FLAT, x0 - cx(i)), a1 = Math.atan2((y1 - cy) / FLAT, x1 - cx(i));
			const span = (((a0 - a1) % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI);
			bottom += ` A${r} ${r * FLAT} 0 ${span > Math.PI ? 1 : 0} 0 ${x1} ${y1}`;
		}
		return { shape: `M150 ${top} L${T[0]} ${T[1]}${bottom} Z`, rim: `M${T[0]} ${T[1]}${bottom}` };
	}
	const SHAPES = TIERS.map((t, i) => outline(t, N[i]));
	// 금빛 줄 — 층마다 비스듬히 늘어진 줄 하나와 구슬
	const GARLAND = TIERS.map(([top, bot, half]) => {
		const h = bot - top;
		const a = [150 - half * 0.62, top + h * 0.5];
		const c = [150, top + h * 0.95];
		const b = [150 + half * 0.66, top + h * 0.38];
		const at = (t: number) => [0, 1].map((k) => (1 - t) ** 2 * a[k] + 2 * (1 - t) * t * c[k] + t * t * b[k]);
		return { d: `M${a[0]} ${a[1]} Q${c[0]} ${c[1]} ${b[0]} ${b[1]}`, beads: [0.15, 0.5, 0.85].map(at) };
	});
	// 별 — 둥근 모서리
	const STAR = Array.from({ length: 10 }, (_, i) => {
		const r = i % 2 ? 10.5 : 23;
		const a = (Math.PI / 5) * i - Math.PI / 2;
		return `${150 + r * Math.cos(a)},${46 + r * Math.sin(a)}`;
	}).join(' ');
	const DOTS = [[30, 40], [70, 92], [258, 52], [272, 140], [36, 176], [226, 24], [96, 30], [262, 230], [22, 260]];
	// 나무 아래 선물 [왼쪽, 폭, 높이, 상자색, 리본색] — 뒤에 놓인 것부터. 바닥은 앞의 것일수록 조금 아래
	const GIFTS: [number, number, number, string, string][] = [
		[84, 30, 32, '#e8b84a', '#c8392f'],
		[184, 28, 34, '#f6f3ea', '#2f6f3e'],
		[56, 36, 24, '#c8392f', '#f6f3ea'],
		[108, 26, 20, '#4f7fa8', '#f6f3ea'],
		[206, 40, 26, '#c8392f', '#e8b84a']
	];
	// 눈송이 — 자리 · 크기 · 빠르기를 흩어 놓는다 (움직임 줄이기면 이 자리에 멈춰 있다)
	const FLAKES = Array.from({ length: 22 }, (_, i) => ({
		x: (i * 37 + 5) % 100,
		y: (i * 151 + 20) % 440,
		d: 4 + (i % 3) * 1.5,
		t: 8 + ((i * 5) % 7),
		dx: ((i * 17) % 41) - 20
	}));
</script>

<div class="tree {skin}" class:small style:background={BG[skin] ?? BG.pine}>
	<svg viewBox="0 0 300 380" aria-hidden="true">
		{#if skin === 'night'}
			{#each DOTS as [x, y], i (i)}<circle cx={x} cy={y} r={i % 3 ? 1.4 : 2} fill="#fff" opacity="0.8" />{/each}
		{/if}
		<ellipse cx="150" cy="350" rx="104" ry="9" fill={skin === 'night' ? '#141b36' : '#000'} opacity={skin === 'night' ? 1 : 0.07} />
		<rect x="132" y="300" width="36" height="50" rx="3" fill="#6b3a22" />

		{#each [2, 1, 0] as t (t)}
			{#if t < 2}<path d={SHAPES[t].shape} fill={SHADE} transform="translate(0 9)" />{/if}
			<path d={SHAPES[t].shape} fill={LEAF} />
			{#if skin === 'snow'}<path d={SHAPES[t].rim} stroke="#fff" stroke-width="7" fill="none" stroke-linecap="round" />{/if}
			<!-- 금빛 줄은 그 층 안에만 -->
			<clipPath id="{uid}-c{t}"><path d={SHAPES[t].shape} /></clipPath>
			<g clip-path="url(#{uid}-c{t})">
				<path d={GARLAND[t].d} stroke={GOLD} stroke-width="4" fill="none" stroke-linecap="round" />
				{#each GARLAND[t].beads as [x, y], i (i)}<circle cx={x} cy={y} r="5.5" fill={GOLD} />{/each}
			</g>
		{/each}

		<polygon points={STAR} fill={GOLD} stroke={GOLD} stroke-width="7" stroke-linejoin="round" />

		{#each GIFTS as [x, w, h, box, rib], i (i)}
			{@const y = (i < 2 ? 350 : 356) - h}
			{@const c = x + w / 2}
			<g class="gift">
				<path d="M{c} {y} q-9 -11 -11 -4 q-1 5 11 4 q9 -11 11 -4 q1 5 -11 4" fill="none" stroke={rib} stroke-width="3" stroke-linejoin="round" />
				<rect {x} {y} width={w} height={h} rx="2.5" fill={box} />
				<rect x={x + 1} y={y + 7} width={w - 2} height="2" fill="#000" opacity="0.14" />
				<rect x={c - 2.5} {y} width="5" height={h} fill={rib} />
				<rect x={x - 2} {y} width={w + 4} height="7" rx="2" fill={box} />
				<rect x={c - 2.5} {y} width="5" height="7" fill={rib} />
			</g>
		{/each}
	</svg>

	{#if !small}
		<div class="flakes" aria-hidden="true">
			{#each FLAKES as f, i (i)}
				<i style:left="{f.x}%" style:top="{f.y}px" style:width="{f.d}px" style:height="{f.d}px" style:--y="{f.y}px" style:--dx="{f.dx}px" style:animation-duration="{f.t}s" style:animation-delay="{-((i * 1.7) % f.t)}s"></i>
			{/each}
		</div>
	{/if}

	{#each shown as n, i (pageNo * PER + i)}
		{@const [x, y] = SLOTS[i]}
		{#if onpick}
			<button class="orn" style:left="{(x / 300) * 100}%" style:top="{(y / 380) * 100}%" onclick={() => onpick(n)} aria-label="{n.alias}의 편지">
				<Ornament code={n.ornament} size={small ? 18 : 34} outline />
				{#if !small}<span class="who">{n.alias}</span>{/if}
			</button>
		{:else}
			<span class="orn" style:left="{(x / 300) * 100}%" style:top="{(y / 380) * 100}%" role="img" aria-label={n.alias ? `${n.alias}의 장식` : '장식'}>
				<Ornament code={n.ornament} size={small ? 18 : 34} outline />
				{#if !small && n.alias}<span class="who">{n.alias}</span>{/if}
			</span>
		{/if}
	{/each}
</div>
{#if pages > 1 && !small}
	<div class="pager">
		<button class="u-tap" onclick={() => (pageNo = Math.max(0, pageNo - 1))} disabled={pageNo === 0} aria-label="앞 쪽">
			<svg viewBox="0 0 8 14" aria-hidden="true"><path d="M7 1L1 7l6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" /></svg>
		</button>
		<span class="num">{pageNo + 1} / {pages}</span>
		<button class="u-tap" onclick={() => (pageNo = Math.min(pages - 1, pageNo + 1))} disabled={pageNo === pages - 1} aria-label="다음 쪽">
			<svg viewBox="0 0 8 14" aria-hidden="true"><path d="M1 1l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" /></svg>
		</button>
	</div>
{/if}

<style>
	.tree {
		position: relative;
		width: 100%;
		max-width: 380px;
		margin: 0 auto;
		aspect-ratio: 300 / 380;
		border-radius: 28px;
		overflow: hidden;
	}
	.tree.small {
		border-radius: 18px;
	}
	svg {
		display: block;
		width: 100%;
		height: 100%;
	}
	/* 눈 — 나무 앞, 장식 · 이름표 뒤. 누르는 것을 가리지 않는다 */
	.flakes {
		position: absolute;
		inset: 0;
		overflow: hidden; /* 떨어지는 눈이 트리 칸을 안쪽에서 스크롤시키지 않게 */
		pointer-events: none;
	}
	.flakes i {
		position: absolute;
		border-radius: 50%;
		background: #fff;
		box-shadow: 0 0 3px rgb(70 95 130 / 0.5);
		animation: fall linear infinite;
	}
	@keyframes fall {
		from { transform: translate(0, calc(-12px - var(--y))); }
		to { transform: translate(var(--dx), calc(490px - var(--y))); }
	}
	.orn {
		position: absolute;
		display: flex;
		flex-direction: column;
		align-items: center;
		transform: translate(-50%, -50%);
		padding: 0;
		background: none;
		border: 0;
		filter: drop-shadow(0 2px 2px rgb(0 0 0 / 0.18));
	}
	button.orn {
		transition: transform 0.18s;
	}
	button.orn:active {
		transform: translate(-50%, -50%) scale(0.9);
	}
	.who {
		max-width: 76px;
		margin-top: 2px;
		padding: 2px 6px;
		border-radius: 999px;
		background: rgb(8 18 40 / 0.62);
		color: #fff;
		font-size: 10px;
		font-weight: 650;
		white-space: nowrap;
		overflow: hidden;
		text-overflow: ellipsis;
		backdrop-filter: blur(4px);
	}
	.pager {
		display: flex;
		align-items: center;
		justify-content: center;
		gap: 16px;
		margin-top: 8px;
		color: var(--text-2);
		font-size: 14px;
	}
	.pager button {
		display: grid;
		place-items: center;
		width: 36px;
		height: 36px;
	}
	.pager button:disabled {
		opacity: 0.3;
	}
	.pager svg {
		width: 8px;
		height: 14px;
	}
</style>
