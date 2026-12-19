<script lang="ts">
	/** 트리 장식 그림 (Phase 113 · 디자인 다시) — 광택 있는 구슬 · 금종 · 사탕 지팡이 · 양말 · 유리 구슬 · 별 · 선물 상자. 모르는 코드는 빨간 구슬 */
	let { code, size = 32 }: { code: string; size?: number } = $props();
	const id = $props.id();
	const BALL: Record<string, [string, string]> = { ball: ['#ff6b6b', '#a3121f'], glass: ['#c9f1ff', '#3a8fc0'] };
	const ball = $derived(BALL[code] ?? (['bell', 'candy', 'sock', 'star', 'gift'].includes(code) ? null : BALL.ball));
</script>

<svg viewBox="0 0 32 32" width={size} height={size} aria-hidden="true">
	<defs>
		<radialGradient id="{id}-g" cx="0.35" cy="0.3" r="0.75">
			<stop offset="0" stop-color={ball?.[0] ?? '#ffe27a'} />
			<stop offset="1" stop-color={ball?.[1] ?? '#b47a12'} />
		</radialGradient>
		<linearGradient id="{id}-cap" x1="0" y1="0" x2="1" y2="0">
			<stop offset="0" stop-color="#9c7a2a" />
			<stop offset="0.5" stop-color="#f3d98a" />
			<stop offset="1" stop-color="#9c7a2a" />
		</linearGradient>
	</defs>
	{#if ball}
		<circle cx="16" cy="18.5" r="10.5" fill="url(#{id}-g)" />
		{#if code === 'glass'}
			<path d="M8 19.5c3 2 13 2 16 0" stroke="#ffffff" stroke-opacity="0.7" stroke-width="1.2" fill="none" />
			<path d="M21 21.5l.9 2 2 .9-2 .9-.9 2-.9-2-2-.9 2-.9z" fill="#fff" />
		{:else}
			<path d="M7 17.5c3 2.2 15 2.2 18 0" stroke="#ffd24d" stroke-width="1.4" fill="none" opacity="0.9" />
		{/if}
		<ellipse cx="12" cy="14" rx="3.2" ry="2" fill="#fff" opacity="0.55" transform="rotate(-30 12 14)" />
		<rect x="13" y="5.5" width="6" height="3.6" rx="1" fill="url(#{id}-cap)" />
		<path d="M16 5.5V3" stroke="#c9a640" stroke-width="1.2" />
	{:else if code === 'bell'}
		<path d="M16 5.5c-5 0-7.6 4-7.6 8.6v4.6L5.6 22.6h20.8l-2.8-3.9v-4.6c0-4.6-2.6-8.6-7.6-8.6z" fill="url(#{id}-g)" stroke="#9a6a10" stroke-width="0.8" />
		<circle cx="16" cy="25.2" r="2.4" fill="#9a6a10" />
		<path d="M11.4 12.5c.8-2.4 2.3-3.6 4-4" stroke="#fff6cf" stroke-width="1.6" fill="none" stroke-linecap="round" />
		<path d="M12 4.5c1.5 1 2.5 1 4 0 1.5 1 2.5 1 4 0" stroke="#c8243a" stroke-width="1.6" fill="none" stroke-linecap="round" />
	{:else if code === 'candy'}
		<path d="M20 28V11.5a5 5 0 0 0-10 0" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" />
		<path d="M20 28V11.5a5 5 0 0 0-10 0" fill="none" stroke="#d6283c" stroke-width="5" stroke-linecap="butt" stroke-dasharray="2.6 3" />
		<path d="M18.6 26V12" stroke="#fff" stroke-opacity="0.6" stroke-width="1" />
	{:else if code === 'sock'}
		<path d="M11 5h10v12.5l-.8 2c-1.2 3.4-4.2 7-9 7-3 0-5.2-2-5.2-4.2 0-3 3-4.2 5-6z" fill="#d6283c" stroke="#8f1424" stroke-width="0.9" stroke-linejoin="round" />
		<path d="M8.5 21.5c1.8-.2 3.2.8 3.6 2.6" stroke="#fff" stroke-width="1.6" fill="none" stroke-linecap="round" opacity="0.85" />
		<rect x="9.6" y="3" width="12.8" height="5.4" rx="2.4" fill="#fff" />
		<path d="M13 12h5M13 15h5" stroke="#ffd24d" stroke-width="1.2" stroke-linecap="round" />
	{:else if code === 'star'}
		<path d="M16 3.5l3.7 7.6 8.3 1.2-6 5.9 1.4 8.3L16 22.6l-7.4 3.9L10 18.2l-6-5.9 8.3-1.2z" fill="url(#{id}-g)" stroke="#a7760f" stroke-width="0.9" stroke-linejoin="round" />
		<path d="M16 8l1.8 3.6" stroke="#fff6cf" stroke-width="1.4" stroke-linecap="round" />
	{:else if code === 'gift'}
		<rect x="5" y="13" width="22" height="15" rx="2" fill="#1f7a4a" />
		<rect x="14" y="13" width="4" height="15" fill="#ffd24d" />
		<rect x="4" y="9.5" width="24" height="5" rx="1.6" fill="#26905a" />
		<rect x="14" y="9.5" width="4" height="5" fill="#ffd24d" />
		<path d="M16 9.5c-2-5.5-8.5-5-6.3-1M16 9.5c2-5.5 8.5-5 6.3-1" fill="none" stroke="#ffd24d" stroke-width="2" stroke-linecap="round" />
	{/if}
</svg>
