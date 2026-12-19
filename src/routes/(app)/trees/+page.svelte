<script lang="ts">
	/**
	 * 다른 친구 트리 꾸미러 가기 (Phase 121) — 트리를 만든 학생들을 실명으로 둘러본다. 한 줄에 둘, 누르면 그 트리에 편지를 단다.
	 * 이름순 20명씩 — 더 보기는 누를 때만. 이름으로 찾기.
	 */
	import BackButton from '$lib/ui/BackButton.svelte';
	import XmasTree from '$lib/ui/XmasTree.svelte';
	import { browseTrees, type TreeCard } from '$lib/tree';
	import { errMsg, toast } from '$lib/state.svelte';

	let list = $state<TreeCard[] | null>(null);
	let closed = $state(false);
	let more = $state(false);
	let busy = $state(false);
	let q = $state('');
	let asked = $state('');

	async function load(reset: boolean) {
		if (busy) return;
		busy = true;
		try {
			if (reset) asked = q.trim();
			const r = await browseTrees(asked, reset ? 0 : (list?.length ?? 0));
			if (r.status === 'closed') closed = true;
			const got = r.trees ?? [];
			list = reset ? got : [...(list ?? []), ...got];
			more = got.length === 20;
		} catch (e) {
			toast(errMsg(e));
			list ??= [];
		} finally {
			busy = false;
		}
	}
	$effect(() => {
		void load(true);
	});
</script>

<div class="topbar">
	<BackButton href="/letters" history />
	<span class="title">친구 트리 둘러보기</span>
</div>

<div class="page trees">
	<p class="kicker">MERRY CHRISTMAS</p>
	<h1>누구의 트리를 꾸며 줄까요?</h1>
	<p class="muted">편지는 익명으로 달려요. 트리 주인은 크리스마스에 읽어요</p>
	<form class="find" onsubmit={(e) => (e.preventDefault(), load(true))}>
		<input class="field" type="search" bind:value={q} placeholder="이름으로 찾기" aria-label="이름으로 찾기" enterkeyhint="search" />
	</form>

	{#if closed}
		<p class="muted center">크리스마스 이벤트 기간이 아니에요</p>
	{:else if !list}
		<div class="grid" aria-hidden="true">
			{#each [0, 1, 2, 3] as i (i)}<i class="skeleton card-sk"></i>{/each}
		</div>
	{:else if !list.length}
		<p class="muted center">{asked ? '그 이름의 트리가 없어요' : '아직 트리를 만든 친구가 없어요'}</p>
	{:else}
		<ul class="grid">
			{#each list as t (t.token)}
				<li>
					<a class="card" href="/t/{t.token}" aria-label="{t.name}의 트리, 편지 {t.count}통">
						<XmasTree skin={t.skin} notes={Array.from({ length: Math.min(t.count, 12) }, (_, i) => ({ alias: '', ornament: ['ball', 'bell', 'candy', 'sock', 'glass', 'star', 'gift'][i % 7] }))} small />
						<span class="name">{t.name}</span>
						<span class="sub num">{t.grade ? `${t.grade}학년 · ` : ''}편지 {t.count}통</span>
					</a>
				</li>
			{/each}
		</ul>
		{#if more}
			<button class="btn-ghost" onclick={() => load(false)} disabled={busy} aria-busy={busy}>더 보기</button>
		{/if}
	{/if}
</div>

<style>
	.trees {
		gap: 10px;
		padding-top: 12px;
		padding-bottom: 32px;
	}
	.kicker {
		margin: 0;
		color: var(--xm-red);
		font-size: 12px;
		font-weight: 800;
		letter-spacing: 0.14em;
	}
	h1 {
		margin: 0;
		font-size: 22px;
		font-weight: 700;
		letter-spacing: -0.03em;
	}
	.muted {
		margin: 0;
		font-size: 14px;
	}
	.center {
		margin: 40px auto;
		text-align: center;
	}
	.find {
		margin: 6px 0 4px;
	}
	.grid {
		display: grid;
		grid-template-columns: repeat(2, 1fr);
		gap: 14px 12px;
		margin: 0;
		padding: 0;
		list-style: none;
	}
	.card {
		display: flex;
		flex-direction: column;
		gap: 4px;
		transition: transform 0.15s;
	}
	.card:active {
		transform: scale(0.97);
	}
	.name {
		margin-top: 4px;
		color: var(--text);
		font-size: 15px;
		font-weight: 700;
	}
	.sub {
		color: var(--text-2);
		font-size: 12px;
	}
	.card-sk {
		aspect-ratio: 300 / 380;
		border-radius: 18px;
	}
</style>
