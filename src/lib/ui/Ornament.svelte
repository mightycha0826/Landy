<script lang="ts">
	/** 트리 장식 그림 (Phase 113) — 코드마다 작은 SVG. 모르는 코드는 빨간 구슬 */
	let { code, size = 32 }: { code: string; size?: number } = $props();
</script>

<svg viewBox="0 0 32 32" width={size} height={size} aria-hidden="true">
	{#if code === 'bell'}
		<path d="M16 5c-5 0-8 4-8 9v5l-3 4h22l-3-4v-5c0-5-3-9-8-9z" fill="#e8b33a" stroke="#a8761a" stroke-width="1.2" />
		<circle cx="16" cy="25.5" r="2.6" fill="#a8761a" />
		<path d="M11 12c1-2.5 2.5-3.5 4-4" stroke="#fff3c4" stroke-width="1.6" fill="none" stroke-linecap="round" />
	{:else if code === 'candy'}
		<path d="M20 28V12a5 5 0 0 0-10 0" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" />
		<path d="M20 28V12a5 5 0 0 0-10 0" fill="none" stroke="#d93a3a" stroke-width="5" stroke-linecap="round" stroke-dasharray="3 3" />
	{:else if code === 'sock'}
		<path d="M11 4h10v13l-1 2c-1 3-4 7-9 7-3 0-5-2-5-4 0-3 3-4 5-6z" fill="#d93a3a" stroke="#8f1f1f" stroke-width="1.1" stroke-linejoin="round" />
		<rect x="10" y="3" width="12" height="5" rx="2" fill="#fff" />
	{:else if code === 'glass'}
		<circle cx="16" cy="18" r="11" fill="#8fd3f4" stroke="#3f8fb8" stroke-width="1.2" />
		<path d="M10 14c1.5-3 4-4.5 6.5-4.5" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round" />
		<path d="M21 20l1.2 2.6 2.6 1.2-2.6 1.2L21 27.6l-1.2-2.6-2.6-1.2 2.6-1.2z" fill="#fff" />
		<rect x="13" y="4" width="6" height="4" rx="1" fill="#c9a640" />
	{:else if code === 'star'}
		<path d="M16 3l3.8 7.8 8.6 1.2-6.2 6 1.5 8.5L16 22.4l-7.7 4.1 1.5-8.5-6.2-6 8.6-1.2z" fill="#f5c84b" stroke="#b78a1d" stroke-width="1.2" stroke-linejoin="round" />
	{:else if code === 'gift'}
		<rect x="5" y="12" width="22" height="16" rx="2" fill="#2f8f5b" stroke="#1c5e3a" stroke-width="1.1" />
		<rect x="14" y="12" width="4" height="16" fill="#f5c84b" />
		<rect x="4" y="9" width="24" height="5" rx="1.5" fill="#37a86a" stroke="#1c5e3a" stroke-width="1.1" />
		<path d="M16 9c-2-5-8-5-6-1M16 9c2-5 8-5 6-1" fill="none" stroke="#f5c84b" stroke-width="2" stroke-linecap="round" />
	{:else}
		<circle cx="16" cy="18" r="11" fill="#d93a3a" stroke="#8f1f1f" stroke-width="1.2" />
		<path d="M10 14c1.5-3 4-4.5 6.5-4.5" stroke="#ffb3b3" stroke-width="2" fill="none" stroke-linecap="round" />
		<rect x="13" y="4" width="6" height="4" rx="1" fill="#c9a640" />
	{/if}
</svg>
