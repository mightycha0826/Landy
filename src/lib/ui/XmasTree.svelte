<script lang="ts">
	/**
	 * 크리스마스 트리 장면 (Phase 113 · 디자인 다시) — 밤하늘 · 달빛 · 내리는 눈 · 눈 쌓인 언덕 · 겹겹이 풍성한 트리(물결 가지 끝에 눈) ·
	 * 깜빡이는 전구 · 빛나는 별 · 아래 선물 상자. 모양(skin)마다 하늘 · 잎 색이 다르다: pine 초록 숲 · snow 눈 덮인 · night 별밤(오로라).
	 * 편지 하나가 장식 하나 — 한 쪽에 12개, 넘으면 쪽 넘기기. 장식 아래에 보낸 사람의 익명 이름. onpick 이면 장식을 누른다.
	 * small — 둘러보기 카드용 (이름 · 눈 · 전구 깜빡임 없이 가볍게). 동작 줄이기면 app.css 가 애니메이션을 끈다.
	 */
	import Ornament from './Ornament.svelte';
	import type { Note, Skin } from '$lib/tree';

	let { skin, notes = [], onpick, small = false }: { skin: Skin; notes?: Note[]; onpick?: (n: Note) => void; small?: boolean } = $props();
	const uid = $props.id();

	const PER = 12;
	const SLOTS = [
		[150, 96], [126, 144], [176, 150], [102, 202], [150, 190], [200, 206],
		[128, 232], [176, 236], [80, 276], [122, 268], [180, 270], [222, 278]
	];
	let pageNo = $state(0);
	const pages = $derived(Math.max(1, Math.ceil(notes.length / PER)));
	$effect(() => {
		pageNo = pages - 1; // 새 편지가 오면 마지막 쪽(가장 새 장식)부터
	});
	const shown = $derived(notes.slice(pageNo * PER, pageNo * PER + PER));

	const PAL = {
		pine: { sky: ['#0b1838', '#22346b'], leaf: ['#4cb36f', '#1f6e42'], edge: '#155232', rim: '#e9fff1', rimW: 2.4 },
		snow: { sky: ['#2b3f73', '#8e9bd0'], leaf: ['#5fae9a', '#2a6d63'], edge: '#1f5850', rim: '#ffffff', rimW: 6 },
		night: { sky: ['#040918', '#111f48'], leaf: ['#2d7a55', '#0f3c2b'], edge: '#0a2c1f', rim: '#cfeedd', rimW: 2 }
	} as const;
	const pal = $derived(PAL[skin] ?? PAL.pine);

	// 층 — 꼭대기에서 아래로 넓어지고, 아랫단은 물결(가지 끝)
	const TIERS = [
		[40, 120, 54],
		[82, 184, 84],
		[126, 248, 112],
		[172, 308, 136]
	];
	function body(top: number, bot: number, half: number) {
		const h = bot - top;
		const n = 5;
		const seg = (half * 2) / n;
		let d = `M150 ${top} C${150 - half * 0.3} ${top + h * 0.3} ${150 - half * 0.72} ${bot - h * 0.28} ${150 - half} ${bot}`;
		for (let i = 0; i < n; i++) d += ` q${seg / 2} ${9} ${seg} 0`;
		d += ` C${150 + half * 0.72} ${bot - h * 0.28} ${150 + half * 0.3} ${top + h * 0.3} 150 ${top}Z`;
		return d;
	}
	function rim(bot: number, half: number) {
		const n = 5;
		const seg = (half * 2) / n;
		let d = `M${150 - half} ${bot}`;
		for (let i = 0; i < n; i++) d += ` q${seg / 2} ${9} ${seg} 0`;
		return d;
	}
	// 전구 — 층마다 늘어진 줄 위에
	const LIGHTS = TIERS.flatMap(([top, bot, half], t) => {
		const k = 3 + t * 2;
		return Array.from({ length: k }, (_, i) => {
			const f = (i + 0.5) / k;
			const x = 150 - half * 0.78 + half * 1.56 * f;
			const y = bot - 22 + Math.sin(f * Math.PI) * 10 - (1 - f) * 6;
			return [x, y, (t * 7 + i) % 4] as const;
		});
	});
	const BULB = ['#ffd45c', '#ff6b7a', '#7fd8ff', '#b8ff8f'];
	const SWAG = TIERS.map(([, bot, half]) => `M${150 - half * 0.8} ${bot - 26} Q150 ${bot - 4} ${150 + half * 0.8} ${bot - 30}`);
	const STARS = [[24, 30], [62, 74], [252, 46], [276, 118], [40, 150], [220, 22], [98, 22], [264, 196], [18, 222], [190, 70]];
	const FLAKES = Array.from({ length: 26 }, (_, i) => ({ x: (i * 37) % 300, d: 7 + ((i * 13) % 7), o: (i * 0.73) % 6, r: 1 + (i % 3) * 0.6 }));
</script>

<div class="tree {skin}" class:small>
	<svg viewBox="0 0 300 380" aria-hidden="true">
		<defs>
			<linearGradient id="{uid}-sky" x1="0" y1="0" x2="0" y2="1">
				<stop offset="0" stop-color={pal.sky[0]} />
				<stop offset="1" stop-color={pal.sky[1]} />
			</linearGradient>
			<radialGradient id="{uid}-moon" cx="0.82" cy="0.12" r="0.45">
				<stop offset="0" stop-color="#fff3c9" stop-opacity="0.55" />
				<stop offset="1" stop-color="#fff3c9" stop-opacity="0" />
			</radialGradient>
			<linearGradient id="{uid}-leaf" x1="0" y1="0" x2="1" y2="1">
				<stop offset="0" stop-color={pal.leaf[0]} />
				<stop offset="1" stop-color={pal.leaf[1]} />
			</linearGradient>
			<radialGradient id="{uid}-halo">
				<stop offset="0" stop-color="#ffe9a3" stop-opacity="0.9" />
				<stop offset="1" stop-color="#ffe9a3" stop-opacity="0" />
			</radialGradient>
			<linearGradient id="{uid}-snow" x1="0" y1="0" x2="0" y2="1">
				<stop offset="0" stop-color="#ffffff" />
				<stop offset="1" stop-color="#dfe8f7" />
			</linearGradient>
			<linearGradient id="{uid}-aurora" x1="0" y1="0" x2="1" y2="0">
				<stop offset="0" stop-color="#3cf0b0" stop-opacity="0" />
				<stop offset="0.4" stop-color="#3cf0b0" stop-opacity="0.35" />
				<stop offset="0.75" stop-color="#9d6bff" stop-opacity="0.3" />
				<stop offset="1" stop-color="#9d6bff" stop-opacity="0" />
			</linearGradient>
		</defs>

		<rect width="300" height="380" fill="url(#{uid}-sky)" />
		<rect width="300" height="380" fill="url(#{uid}-moon)" />
		<circle cx="248" cy="48" r="15" fill="#fff6dc" opacity="0.95" />
		<circle cx="243" cy="44" r="3" fill="#e8dcb4" opacity="0.6" />
		<circle cx="252" cy="54" r="2" fill="#e8dcb4" opacity="0.5" />
		{#if skin === 'night'}
			<path d="M-10 92 C60 50 120 110 190 66 S290 40 320 70 L320 104 C260 84 210 132 150 112 S40 96 -10 128Z" fill="url(#{uid}-aurora)" />
		{/if}
		{#each STARS as [x, y], i (i)}
			<circle class="twinkle" cx={x} cy={y} r={i % 3 === 0 ? 1.6 : 1.1} fill="#fff" style:--o="{(i * 0.37) % 2}s" />
		{/each}

		<!-- 언덕 -->
		<path d="M0 322 Q70 300 150 316 T300 308 V380 H0Z" fill="#c9d6ee" opacity="0.6" />
		<path d="M0 336 Q90 318 170 334 T300 330 V380 H0Z" fill="url(#{uid}-snow)" />

		<!-- 줄기 · 그림자 -->
		<ellipse cx="150" cy="334" rx="96" ry="8" fill="#0b1838" opacity="0.18" />
		<rect x="139" y="300" width="22" height="32" rx="3" fill="#7a4a2a" />
		<rect x="150" y="300" width="11" height="32" rx="2" fill="#5e3820" />

		<!-- 층 (아래부터) -->
		{#each [...TIERS].reverse() as [top, bot, half] (top)}
			<path d={body(top, bot, half)} fill={pal.edge} transform="translate(0 4)" />
			<path d={body(top, bot, half)} fill="url(#{uid}-leaf)" />
			<path d="M150 {top + 6} C{150 - half * 0.25} {top + (bot - top) * 0.35} {150 - half * 0.55} {bot - (bot - top) * 0.3} {150 - half * 0.82} {bot - 6}" stroke="#ffffff" stroke-opacity="0.12" stroke-width="7" fill="none" stroke-linecap="round" />
			<path d={rim(bot, half)} stroke={pal.rim} stroke-width={pal.rimW} fill="none" stroke-linecap="round" stroke-linejoin="round" opacity="0.95" />
		{/each}

		<!-- 금빛 줄 · 전구 -->
		{#each SWAG as d (d)}
			<path {d} stroke="#f3d27c" stroke-width="1.4" fill="none" opacity="0.75" />
		{/each}
		{#each LIGHTS as [x, y, c], i (i)}
			<circle cx={x} cy={y} r="5" fill={BULB[c]} opacity="0.22" class="glow" style:--o="{(i * 0.29) % 1.8}s" />
			<circle cx={x} cy={y} r="2.2" fill={BULB[c]} class="bulb" style:--o="{(i * 0.29) % 1.8}s" />
		{/each}

		<!-- 별 -->
		<circle cx="150" cy="34" r="30" fill="url(#{uid}-halo)" class="halo" />
		<path d="M150 14l6.2 12.6 13.9 2-10 9.8 2.4 13.8L150 45.7l-12.5 6.5 2.4-13.8-10-9.8 13.9-2z" fill="#ffd24d" stroke="#c9921c" stroke-width="1.3" stroke-linejoin="round" />
		<path d="M150 20l3.6 7.4" stroke="#fff6cf" stroke-width="1.6" stroke-linecap="round" />

		<!-- 선물 -->
		<g>
			<rect x="88" y="310" width="30" height="22" rx="2.5" fill="#c8243a" />
			<rect x="100" y="310" width="6" height="22" fill="#ffd24d" />
			<rect x="86" y="306" width="34" height="7" rx="2" fill="#de3249" />
			<path d="M103 306c-4-7-11-6-8-1M103 306c4-7 11-6 8-1" stroke="#ffd24d" stroke-width="2" fill="none" stroke-linecap="round" />
			<rect x="178" y="312" width="34" height="20" rx="2.5" fill="#1f7a4a" />
			<rect x="192" y="312" width="6" height="20" fill="#f4f1e6" />
			<rect x="176" y="308" width="38" height="6" rx="2" fill="#26905a" />
			<rect x="160" y="320" width="18" height="13" rx="2" fill="#e7b53c" />
			<rect x="167" y="320" width="4" height="13" fill="#c8243a" />
		</g>

		{#if !small}
			<g class="snowfall">
				{#each FLAKES as f, i (i)}
					<circle class="flake" cx={f.x} cy="-8" r={f.r} fill="#fff" style:--d="{f.d}s" style:--o="{-f.o}s" />
				{/each}
			</g>
		{/if}
	</svg>

	{#each shown as n, i (pageNo * PER + i)}
		{@const [x, y] = SLOTS[i]}
		{#if onpick}
			<button class="orn" style:left="{(x / 300) * 100}%" style:top="{(y / 380) * 100}%" onclick={() => onpick(n)} aria-label="{n.alias}의 편지">
				<Ornament code={n.ornament} size={small ? 18 : 34} />
				{#if !small}<span class="who">{n.alias}</span>{/if}
			</button>
		{:else}
			<span class="orn" style:left="{(x / 300) * 100}%" style:top="{(y / 380) * 100}%" role="img" aria-label="{n.alias}의 장식">
				<Ornament code={n.ornament} size={small ? 18 : 34} />
				{#if !small}<span class="who">{n.alias}</span>{/if}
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
		background: #0b1838;
		box-shadow:
			0 18px 40px -18px rgb(8 20 50 / 0.55),
			inset 0 0 0 1px rgb(255 255 255 / 0.08);
	}
	.tree.small {
		border-radius: 18px;
		box-shadow: 0 8px 20px -12px rgb(8 20 50 / 0.5);
	}
	svg {
		display: block;
		width: 100%;
		height: 100%;
	}
	.twinkle {
		animation: twinkle 2.6s ease-in-out infinite;
		animation-delay: var(--o);
	}
	.bulb,
	.glow {
		animation: blink 1.8s ease-in-out infinite;
		animation-delay: var(--o);
	}
	.halo {
		animation: halo 3s ease-in-out infinite;
		transform-origin: 150px 34px;
	}
	.flake {
		animation: fall var(--d) linear infinite;
		animation-delay: var(--o);
	}
	.small .twinkle,
	.small .bulb,
	.small .glow,
	.small .halo {
		animation: none;
	}
	@keyframes twinkle {
		50% {
			opacity: 0.25;
		}
	}
	@keyframes blink {
		50% {
			opacity: 0.45;
		}
	}
	@keyframes halo {
		50% {
			transform: scale(1.15);
			opacity: 0.75;
		}
	}
	@keyframes fall {
		from {
			transform: translate(0, 0);
		}
		to {
			transform: translate(-18px, 400px);
		}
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
		filter: drop-shadow(0 3px 4px rgb(0 0 0 / 0.35));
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
