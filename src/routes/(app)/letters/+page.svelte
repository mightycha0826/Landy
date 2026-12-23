<script lang="ts">
	/**
	 * 익명편지 탭 (Phase 121) — 크리스마스 기간에는 내 트리가 바로 뜬다. 왼쪽 위 작은 "익명편지 쓰러가기" 로 편지함(?mail).
	 * 알림에서 온 편지(?take) · 기간이 아니면 늘 편지함. 기간은 설정에 실려 와서 따로 묻지 않는다.
	 */
	import { page } from '$app/state';
	import TopbarMe from '$lib/ui/TopbarMe.svelte';
	import MyTree from '$lib/xmas/MyTree.svelte';
	import Mailbox from './Mailbox.svelte';
	import { treeTab } from '$lib/tree';
	import { tabSwitcher } from '$lib/tabBack.svelte';

	const switchTab = tabSwitcher();
	const treeMode = $derived(treeTab(page.url));
</script>

{#if treeMode}
	<div class="topbar root">
		<a class="xm-switch" href="/letters?mail=1" onclick={(e) => switchTab(e, '/letters?mail=1')}>
			<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3.5 7A1.5 1.5 0 0 1 5 5.5h14A1.5 1.5 0 0 1 20.5 7v10a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 17zM4 6.5l8 6 8-6" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" /></svg>
			익명편지 쓰러가기
		</a>
		<h1 class="sr-only">내 트리</h1>
		<span class="grow"></span>
		<TopbarMe />
	</div>
	<MyTree />
{:else}
	<Mailbox />
{/if}

<style>
	.grow {
		flex: 1;
	}
</style>
