<script lang="ts">
	/** 신고 시트 윗부분 — 사유 고르기 + 운영진에게 남길 말. 제출 버튼은 시트 쪽에 둔다. 사유 목록은 lib/reportReasons.ts 하나 */
	import type { ReportReason } from '$lib/chat/types';
	import { REPORT_REASONS } from '$lib/reportReasons';
	let {
		reason = $bindable(null),
		note = $bindable(''),
		title,
		intro,
		omit = []
	}: { reason?: ReportReason | null; note?: string; title: string; intro: string; omit?: ReportReason[] } = $props();
</script>

<div class="report">
	<h3>{title}</h3>
	<p class="warn left">{intro}</p>
	<div class="reasons" role="group" aria-label="신고 사유">
		{#each REPORT_REASONS.filter((x) => !omit.includes(x.v)) as r (r.v)}
			<button class="reason" class:on={reason === r.v} aria-pressed={reason === r.v} onclick={() => (reason = r.v)}>{r.label}</button>
		{/each}
	</div>
	{#if reason === 'catfish'}
		<p class="catfish-info">다른 사람인 척하며 속인 내용을 알려 주세요. 운영진이 사칭 사실을 확인하면 최대 채팅방 5개, 랜덤 닉네임 변경권 5개, ‘넷카마 킬러’ 금뱃지를 드려요. 보상은 계정당 한 번 지급돼요.</p>
	{/if}
	<textarea class="note" bind:value={note} rows="2" maxlength="1000" aria-label="운영진에게 더 알려줄 내용 (선택)" placeholder="운영진에게 더 알려줄 내용 (선택)"></textarea>
</div>

<style>
	.report {
		padding: 8px var(--pad) 12px;
	}
	h3 {
		margin: 4px 0 8px;
		font-size: 16px;
		font-weight: 600;
	}
	.reasons {
		display: flex;
		flex-wrap: wrap;
		gap: 6px;
		margin-bottom: 10px;
	}
	.reason {
		min-height: 44px;
		padding: 0 12px;
		border: 1px solid var(--line);
		border-radius: 999px;
		font-size: 14px;
	}
	.reason.on {
		border-color: var(--text);
		background: var(--text);
		color: var(--bg);
		font-weight: 600;
	}
	.note {
		width: 100%;
		padding: 10px 12px;
		border: 1px solid var(--line);
		border-radius: var(--r-sm);
		background: var(--surface);
		outline: none;
		resize: none;
		font-size: 16px; /* 16px 미만이면 아이폰이 확대한다 (Phase 41) */
	}
	.catfish-info {
		margin: 0 0 12px;
		color: var(--text-2);
		font-size: 14px;
		line-height: 1.6;
	}
</style>
