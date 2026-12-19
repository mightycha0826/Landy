<script lang="ts">
	/**
	 * 크리스마스 트리 그림 (Phase 113) — 편지 하나가 장식 하나. 한 쪽에 12개, 넘으면 쪽 넘기기.
	 * 장식 아래에 보낸 사람의 익명 이름. onpick 이 있으면 장식을 누를 수 있다 (내 트리 — 공개 뒤 편지 읽기).
	 */
	import Ornament from './Ornament.svelte';
	import type { Note, Skin } from '$lib/tree';

	let { skin, notes = [], onpick, small = false }: { skin: Skin; notes?: Note[]; onpick?: (n: Note) => void; small?: boolean } = $props();

	const PER = 12;
	const SLOTS = [
		[150, 88], [128, 122], [172, 122], [112, 165], [150, 158], [188, 165],
		[98, 207], [202, 207], [82, 262], [124, 252], [176, 252], [218, 262]
	];
	let pageNo = $state(0);
	const pages = $derived(Math.max(1, Math.ceil(notes.length / PER)));
	// 새 편지가 오면 마지막 쪽(가장 새 장식)부터
	$effect(() => {
		pageNo = pages - 1;
	});
	const shown = $derived(notes.slice(pageNo * PER, pageNo * PER + PER));
	const leaf = $derived(skin === 'night' ? ['#1f6b45', '#17573a', '#124a30'] : ['#3a9a5c', '#2f8a50', '#277a45']);
</script>

<div class="tree {skin}" class:small>
	<svg viewBox="0 0 300 360" aria-hidden="true">
		{#if skin === 'night'}
			{#each [[30, 40], [260, 60], [60, 120], [240, 150], [40, 220], [270, 250], [120, 30], [200, 20]] as [x, y] (x + ':' + y)}
				<circle cx={x} cy={y} r="1.6" fill="#fff" opacity="0.8" />
			{/each}
		{/if}
		<rect x="136" y="300" width="28" height="34" rx="3" fill="#7a4b2a" />
		<path d="M150 170 L45 300 L255 300 Z" fill={leaf[2]} />
		<path d="M150 95 L70 210 L230 210 Z" fill={leaf[1]} />
		<path d="M150 40 L95 130 L205 130 Z" fill={leaf[0]} />
		{#if skin === 'snow'}
			<path d="M150 40 L132 70 Q141 76 150 70 Q159 76 168 70 Z" fill="#fff" />
			<path d="M150 95 L124 132 Q137 140 150 132 Q163 140 176 132 Z" fill="#fff" opacity="0.95" />
			<path d="M150 170 L116 214 Q133 224 150 214 Q167 224 184 214 Z" fill="#fff" opacity="0.95" />
			<ellipse cx="150" cy="334" rx="120" ry="10" fill="#fff" />
		{/if}
		<path d="M150 14l6.5 13.3 14.7 2.1-10.6 10.3 2.5 14.6L150 47.4l-13.1 6.9 2.5-14.6-10.6-10.3 14.7-2.1z" fill="#f5c84b" stroke="#b78a1d" stroke-width="1.5" stroke-linejoin="round" />
	</svg>
	{#each shown as n, i (pageNo * PER + i)}
		{@const [x, y] = SLOTS[i]}
		{#if onpick}
			<button class="orn" style:left="{(x / 300) * 100}%" style:top="{(y / 360) * 100}%" onclick={() => onpick(n)} aria-label="{n.alias}의 편지">
				<Ornament code={n.ornament} size={small ? 20 : 34} />
				{#if !small}<span class="who">{n.alias}</span>{/if}
			</button>
		{:else}
			<span class="orn" style:left="{(x / 300) * 100}%" style:top="{(y / 360) * 100}%" role="img" aria-label="{n.alias}의 장식">
				<Ornament code={n.ornament} size={small ? 20 : 34} />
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
		max-width: 360px;
		margin: 0 auto;
		aspect-ratio: 300 / 360;
		border-radius: 24px;
		overflow: hidden;
		background: linear-gradient(#eaf6ee, #d6ecdd);
	}
	.tree.snow {
		background: linear-gradient(#e6eef7, #cfdcea);
	}
	.tree.night {
		background: linear-gradient(#0f1d3a, #23345e);
	}
	.tree.small {
		border-radius: 16px;
	}
	svg {
		display: block;
		width: 100%;
		height: 100%;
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
	}
	button.orn:active {
		transform: translate(-50%, -50%) scale(0.92);
	}
	.who {
		max-width: 72px;
		margin-top: 1px;
		padding: 1px 5px;
		border-radius: 6px;
		background: rgb(255 255 255 / 0.85);
		color: #24412f;
		font-size: 10px;
		font-weight: 650;
		white-space: nowrap;
		overflow: hidden;
		text-overflow: ellipsis;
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
