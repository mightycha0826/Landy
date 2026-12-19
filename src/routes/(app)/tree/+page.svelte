<script lang="ts">
	/** 내 트리 (Phase 113) — 익명편지 탭과 같은 화면 (lib/xmas/MyTree). 예전 링크 · 뒤로 가기용 */
	import BackButton from '$lib/ui/BackButton.svelte';
	import MyTree from '$lib/xmas/MyTree.svelte';
</script>

<div class="topbar">
	<BackButton href="/letters" history />
	<span class="title">내 트리</span>
</div>
<MyTree />
