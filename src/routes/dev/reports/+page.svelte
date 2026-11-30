<script lang="ts">
	import ReportPicker from '$lib/ui/ReportPicker.svelte';
	import Sheet from '$lib/ui/Sheet.svelte';
	import Badge from '$lib/ui/Badge.svelte';
	import type { ReportReason } from '$lib/chat/types';
	let reason = $state<ReportReason | null>('catfish');
	let note = $state('');
</script>

<svelte:head><title>넷카마 신고 미리보기 · Landy</title></svelte:head>
<main>
	<header><span>Landy.</span><span>대화</span></header>
	<div class="preview"><Badge code="catfish_killer" title="넷카마 킬러" tier={3} size={130} /><h1>넷카마 킬러</h1><p>운영진이 확인하고 드리는 금뱃지</p></div>
</main>
<Sheet label="신고하기" onclose={() => {}}>
	<ReportPicker bind:reason bind:note title="무엇이 문제였나요?" intro="신고하면 자동으로 차단돼요." />
	<button class="item danger" disabled={!reason}>신고하기</button>
	<button class="item">취소</button>
</Sheet>

<style>
	main { max-width: 430px; margin: auto; }
	header { display: flex; justify-content: space-between; padding: 24px; font-weight: 700; }
	.preview { text-align: center; padding: 40px 20px; }
	h1 { font-size: 22px; }
	p { font-size: 14px; color: var(--text-2); }
</style>
