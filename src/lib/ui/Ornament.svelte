<script lang="ts">
	/** 트리 장식 그림 (Phase 113 · 납작한 그림으로 다시) — 빨간 구슬 · 금종 · 사탕 지팡이 · 양말 · 하얀 구슬 · 별 · 선물 상자. 모르는 코드는 빨간 구슬. outline 이면 두꺼운 흰 테두리(스티커처럼) */
	let { code, size = 32, outline = false }: { code: string; size?: number; outline?: boolean } = $props();
	const BALL: Record<string, string> = { ball: '#c8392f', glass: '#f6f3ea' };
	const ball = $derived(BALL[code] ?? (['bell', 'candy', 'sock', 'star', 'gift'].includes(code) ? null : BALL.ball));
</script>

{#snippet shape()}
	{#if ball}
		<path d="M16 3.5v4" stroke="#e8b84a" stroke-width="1.6" stroke-linecap="round" />
		<rect x="13" y="6" width="6" height="4" rx="1.2" fill="#e8b84a" />
		<circle cx="16" cy="19" r="10.5" fill={ball} />
		<circle cx="12.2" cy="15.2" r="2.2" fill="#fff" opacity={code === 'glass' ? 0 : 0.35} />
		{#if code === 'glass'}<circle cx="16" cy="19" r="10.5" fill="none" stroke="#d9d3c3" stroke-width="1" />{/if}
	{:else if code === 'bell'}
		<path d="M16 6c-5 0-7.5 4-7.5 8.5v4.5l-3 4h21l-3-4v-4.5C23.5 10 21 6 16 6z" fill="#e8b84a" stroke-linejoin="round" />
		<circle cx="16" cy="25.5" r="2.6" fill="#c8392f" />
		<circle cx="16" cy="5" r="1.8" fill="#c8392f" />
	{:else if code === 'candy'}
		<path d="M20 28V11.5a5 5 0 0 0-10 0" fill="none" class="cane" stroke="#f6f3ea" stroke-width="5" stroke-linecap="round" />
		<path d="M20 28V11.5a5 5 0 0 0-10 0" fill="none" stroke="#c8392f" stroke-width="5" stroke-dasharray="2.6 3" />
	{:else if code === 'sock'}
		<path d="M11 6h10v11.5l-.8 2c-1.2 3.4-4.2 7-9 7-3 0-5.2-2-5.2-4.2 0-3 3-4.2 5-6z" fill="#c8392f" stroke-linejoin="round" />
		<rect x="9.6" y="3.5" width="12.8" height="5" rx="2.2" fill="#f6f3ea" />
	{:else if code === 'star'}
		<path d="M16 4.5l3.5 7.1 7.8 1.1-5.6 5.5 1.3 7.8L16 22.3l-7 3.7 1.3-7.8-5.6-5.5 7.8-1.1z" fill="#e8b84a" stroke="#e8b84a" stroke-width="2" stroke-linejoin="round" />
	{:else if code === 'gift'}
		<rect x="5.5" y="13" width="21" height="14.5" rx="1.5" fill="#c8392f" />
		<rect x="4.5" y="9.5" width="23" height="5" rx="1.5" fill="#d9493f" />
		<rect x="14" y="9.5" width="4" height="18" fill="#e8b84a" />
		<path d="M16 9.5c-2-5-8-4.5-6-1M16 9.5c2-5 8-4.5 6-1" fill="none" stroke="#e8b84a" stroke-width="2" stroke-linecap="round" />
	{/if}
{/snippet}

<svg viewBox="0 0 32 32" width={size} height={size} aria-hidden="true">
	<!-- 테두리 = 같은 그림을 두꺼운 흰 선으로 먼저 한 번 -->
	{#if outline}<g class="halo">{@render shape()}</g>{/if}
	{@render shape()}
</svg>

<style>
	svg {
		overflow: visible;
	}
	.halo * {
		stroke: #fff;
		stroke-width: 7;
		stroke-dasharray: none;
		stroke-linejoin: round;
		opacity: 1;
	}
	.halo .cane {
		stroke-width: 11.5;
	}
</style>
