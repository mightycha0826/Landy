<script lang="ts" module>
	/**
	 * 익명 아바타 (Phase 40 다시 그림) — 이름으로 뽑은 그라데이션 구슬. 글자는 넣지 않는다.
	 * 사진이 없는 앱이라 이름만으로 사람을 구분한다: 같은 이름 = 같은 구슬, 이름이 바뀌면 구슬도 바뀐다
	 * (방·편지마다 이름이 바뀌므로 "매번 새로운 사람"이라는 신호).
	 *   색: 이름에 색 낱말이 있으면 그 색 계열(노란 · 파란/푸른 · 초록 · 보라 · 하얀 · 까만 · 붉은), 없으면 이름 해시로 고른 팔레트
	 *   모양: 팔레트의 네 색을 비스듬한 바탕 + 빛 번짐 세 개(자리 · 크기도 해시로)로 겹친 메시 그라데이션 + 위쪽 빛 반사
	 * online 이면 오른쪽 아래 초록 점.
	 */
	type Palette = [string, string, string, string];
	const PALETTES: Palette[] = [
		['#ff7a59', '#ff3d7f', '#ffc15e', '#ff9ecf'], // 노을
		['#ffb199', '#ff6f91', '#ffd6a5', '#ff9671'], // 복숭아
		['#e0457b', '#8e2de2', '#ff8fab', '#c77dff'], // 베리
		['#b388ff', '#7c4dff', '#ffc2e2', '#8fd3ff'], // 라일락
		['#3a8dff', '#00c6ff', '#8e7dff', '#9ff3ff'], // 바다
		['#12c2c9', '#2f80ed', '#a8ffce', '#6dd5ed'], // 석호
		['#3ddc97', '#12b8a6', '#c6f6a4', '#7fe7ff'], // 민트
		['#a8e063', '#2fc58b', '#fff27a', '#5ee3c1'], // 라임
		['#ffd86b', '#ff9f43', '#fff3a3', '#ffb3c1'], // 레몬
		['#ff6b6b', '#ffa94d', '#ffd3b6', '#f06595'], // 산호
		['#5f5bd8', '#c850c0', '#ffcc70', '#7f7fd5'] // 저녁
	];
	// 이름에 든 색 낱말 → 그 색 계열 (서버의 이름 낱말 목록: 노란 · 파란 · 초록 · 보라 · 하얀 · 까만 · 붉은)
	const WORDS: [string, Palette][] = [
		['노란', PALETTES[8]],
		['파란', PALETTES[4]],
		['푸른', PALETTES[4]],
		['초록', PALETTES[6]],
		['보라', PALETTES[3]],
		['하얀', ['#dcd6f2', '#b9c8f5', '#ffffff', '#f7d6f4']],
		['까만', ['#232a4d', '#4b2a6b', '#6b5bd6', '#1e90a8']],
		['붉은', ['#ff4d5a', '#c9184a', '#ff8a5b', '#ff9ebb']]
	];

	/** FNV-1a — 비슷한 이름도 멀리 흩어지게 */
	function hash(s: string) {
		let h = 0x811c9dc5;
		for (const ch of s) {
			h ^= ch.codePointAt(0)!;
			h = Math.imul(h, 0x01000193) >>> 0;
		}
		return h;
	}

	const cache = new Map<string, string>();
	function meshOf(name: string) {
		const hit = cache.get(name);
		if (hit) return hit;
		const h = hash(name);
		const [a, b, c, d] = WORDS.find(([w]) => name.includes(w))?.[1] ?? PALETTES[h % PALETTES.length];
		const bit = (shift: number, mod: number) => (h >>> shift) % mod;
		const angle = bit(4, 360);
		const bg = [
			`radial-gradient(circle at ${12 + bit(8, 30)}% ${10 + bit(11, 30)}%, ${c} 0, transparent ${52 + bit(14, 14)}%)`,
			`radial-gradient(circle at ${62 + bit(17, 30)}% ${58 + bit(20, 32)}%, ${d} 0, transparent ${48 + bit(23, 16)}%)`,
			`radial-gradient(circle at ${bit(26, 2) ? 85 : 15}% ${80 - bit(27, 20)}%, ${b} 0, transparent 55%)`,
			`linear-gradient(${angle}deg, ${a}, ${b})`
		].join(', ');
		cache.set(name, bg);
		return bg;
	}
</script>

<script lang="ts">
	// frame — 쿠키 상점 프로필 테두리 (Phase 112): fr_snowflake · fr_ribbon · fr_santa
	let { name, size = 32, online = false, frame = null }: { name: string; size?: number; online?: boolean; frame?: string | null } = $props();
</script>

<span class="av" style:width="{size}px" style:height="{size}px" style:background={meshOf(name)}>
	{#if frame === 'fr_snowflake'}
		<span class="fr snow" aria-hidden="true"><svg viewBox="0 0 24 24"><path d="M12 2v20M3.3 7l17.4 10M3.3 17L20.7 7M9.5 3.5 12 6l2.5-2.5M9.5 20.5 12 18l2.5 2.5" stroke="#4a9be0" stroke-width="2" stroke-linecap="round" fill="none" /></svg></span>
	{:else if frame === 'fr_ribbon'}
		<span class="fr ribbon" aria-hidden="true"><svg viewBox="0 0 32 20"><path d="M16 10C11 2 3 2 3 7s8 6 13 3c5 3 13 2 13-3s-8-5-13 3z" fill="#e0384f" /><circle cx="16" cy="10" r="3.2" fill="#b81f37" /><path d="M14 12l-4 7M18 12l4 7" stroke="#e0384f" stroke-width="2.6" stroke-linecap="round" /></svg></span>
	{:else if frame === 'fr_santa'}
		<span class="fr santa" aria-hidden="true"><svg viewBox="0 0 32 28"><path d="M4 22C6 10 14 3 24 5c3 .6 4 4 5 9-3-3-6-4-8-3 2 3 3 7 3 11z" fill="#d92f3e" /><rect x="2" y="20" width="25" height="6" rx="3" fill="#fff" stroke="#e5e5e5" /><circle cx="29" cy="15" r="3" fill="#fff" stroke="#e5e5e5" /></svg></span>
	{/if}
	{#if online}<span class="dot" style:width="{Math.max(10, size * 0.28)}px" style:height="{Math.max(10, size * 0.28)}px"></span>{/if}
</span>

<style>
	.av {
		position: relative;
		flex: none;
		display: block;
		border-radius: 50%;
		/* 구슬 테두리 — 밝은 바탕에서도 윤곽이 보이게 아주 옅은 안쪽 선 + 아래쪽 그늘 */
		box-shadow:
			inset 0 0 0 1px rgb(255 255 255 / 0.22),
			inset 0 -0.18em 0.5em rgb(40 0 40 / 0.1);
		font-size: 10px;
	}
	/* 위쪽 빛 반사 — 유리 구슬처럼 */
	.av::after {
		content: '';
		position: absolute;
		inset: 0;
		border-radius: inherit;
		background: radial-gradient(60% 45% at 32% 22%, rgb(255 255 255 / 0.42), transparent 70%);
		pointer-events: none;
	}
	/* 프로필 테두리 (Phase 112) — 아바타 크기에 맞춰 % 로 */
	.fr {
		position: absolute;
		z-index: 1;
		pointer-events: none;
	}
	.fr svg {
		display: block;
		width: 100%;
		height: 100%;
	}
	.fr.snow {
		inset: -8%;
		border-radius: 50%;
		box-shadow: 0 0 0 2px #cfe8ff, 0 0 0 4px #6fb6f0;
	}
	.fr.snow svg {
		position: absolute;
		top: -6%;
		right: -6%;
		width: 38%;
		height: 38%;
		border-radius: 50%;
		background: #fff;
	}
	.fr.ribbon {
		inset: -6%;
		border-radius: 50%;
		box-shadow: 0 0 0 3px #e0384f;
	}
	.fr.ribbon svg {
		position: absolute;
		left: 30%;
		bottom: -16%;
		width: 40%;
		height: 26%;
	}
	.fr.santa {
		left: -14%;
		top: -30%;
		width: 72%;
		height: 63%;
		transform: rotate(-18deg);
	}
	.dot {
		position: absolute;
		z-index: 1;
		right: -1px;
		bottom: -1px;
		border-radius: 50%;
		background: #3ec70b;
		border: 2px solid var(--bg);
	}
</style>
