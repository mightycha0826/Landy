<script lang="ts">
	/** 쿠키 수 — "쿠키 300개" 대신 쿠키 그림 + 숫자 (크리스마스 전체에서 같이 쓴다) */
	let { n, size = 16 }: { n: number | string; size?: number } = $props();
</script>

<span class="ck" aria-label="쿠키 {n}개" style:--s="{size}px">
	<svg viewBox="0 0 24 24" aria-hidden="true">
		<circle cx="12" cy="12" r="10" fill="#d99a4e" />
		<path d="M21.6 10.2A10 10 0 1 1 13.8 2.2a3 3 0 0 0 3.4 3.6 3 3 0 0 0 4.4 4.4z" fill="#e8b46a" />
		<circle cx="8" cy="9" r="1.5" fill="#5b3216" />
		<circle cx="13" cy="13" r="1.6" fill="#5b3216" />
		<circle cx="8.5" cy="15.5" r="1.3" fill="#5b3216" />
		<circle cx="15.5" cy="17" r="1.1" fill="#5b3216" />
		<circle cx="12" cy="7.6" r="0.9" fill="#5b3216" />
	</svg>
	<span class="num" aria-hidden="true">{n}</span>
</span>

<style>
	.ck {
		display: inline-flex;
		align-items: center;
		gap: 0.28em;
		white-space: nowrap;
		font-variant-numeric: tabular-nums;
	}
	svg {
		flex: none;
		width: var(--s);
		height: var(--s);
	}
</style>
