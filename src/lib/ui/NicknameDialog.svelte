<script lang="ts">
	/**
	 * 닉네임 바꾸기 창 (Phase 102 · 121) — 프로필의 닉네임 옆 펜을 누르면 화면을 어둡게 하고 가운데에 뜬다.
	 * 바꾸려면 닉네임 변경권 1장 — 새 이름은 서버가 무작위로 정한다. "닉네임 변경권" 을 누르면 얻는 법을 펼친다.
	 * 뒤로가기 · 바깥 누르기 · Esc 로 닫힌다 (lib/overlay.svelte.ts).
	 */
	import { fade, scale } from 'svelte/transition';
	import Avatar from './Avatar.svelte';
	import { focustrap } from '$lib/focustrap';
	import { backClose } from '$lib/overlay.svelte';
	import { rerollNickname } from '$lib/achievements';
	import { S, errMsg, toast } from '$lib/state.svelte';

	let { tickets, onclose, onused }: { tickets: number; onclose: () => void; onused: (left: number) => void } = $props();

	let busy = $state(false);
	let how = $state(false);
	let picked = $state<string | null>(null);
	const close = () => !busy && onclose();
	backClose(close);

	async function use() {
		if (busy || tickets <= 0) return;
		busy = true;
		try {
			const r = await rerollNickname();
			if (r.status === 'ok' && r.nickname) {
				if (S.profile) S.profile.nickname = r.nickname;
				picked = r.nickname;
				onused(r.tickets ?? 0);
			} else if (r.status === 'no_ticket') {
				onused(0);
				toast('남은 변경권이 없어요');
			} else toast(r.status === 'not_eligible' ? '지금은 닉네임을 바꿀 수 없어요' : '다시 시도해 주세요');
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = false;
		}
	}
</script>

<svelte:window onkeydown={(e) => e.key === 'Escape' && close()} />

<div class="dim" transition:fade={{ duration: 160 }} onclick={close} aria-hidden="true"></div>
<div class="wrap">
	<div class="box" role="dialog" aria-modal="true" aria-labelledby="nick-h" use:focustrap transition:scale={{ start: 0.94, duration: 180 }}>
		{#if picked}
			<Avatar name={picked} size={64} frame={S.frame} />
			<p class="kick">새 닉네임</p>
			<h2 id="nick-h">{picked}</h2>
			<p class="muted">남은 변경권 <b class="num">{tickets}장</b></p>
			<button class="btn" onclick={onclose}>확인</button>
		{:else}
			<Avatar name={S.profile?.nickname ?? ''} size={64} frame={S.frame} />
			<h2 id="nick-h">이름을 변경하시겠습니까?</h2>
			<p class="now">지금 이름 <strong>{S.profile?.nickname}</strong></p>
			<p class="muted">
				이름을 바꾸려면 <button class="link" onclick={() => (how = !how)} aria-expanded={how}>닉네임 변경권</button>이 필요해요.
				새 이름은 무작위로 정해지고 되돌릴 수 없어요.
			</p>
			{#if how}
				<div class="how" transition:fade={{ duration: 120 }}>
					<p class="how-t">닉네임 변경권은 이렇게 얻어요</p>
					<ul>
						<li>가입하면 1장</li>
						<li>처음으로 뱃지를 따면 1장</li>
						<li>금 뱃지를 딸 때마다 1장 (크리스마스 금 뱃지도)</li>
						<li>운영진이 이벤트로 주기도 해요</li>
					</ul>
				</div>
			{/if}
			<p class="have">가진 변경권 <b class="num">{tickets}장</b></p>
			<button class="btn" onclick={use} disabled={busy || tickets <= 0} aria-busy={busy}>{busy ? '바꾸는 중' : tickets > 0 ? '변경권 1장으로 바꾸기' : '변경권이 없어요'}</button>
			<button class="later u-tap" onclick={close} disabled={busy}>취소</button>
		{/if}
	</div>
</div>

<style>
	.dim {
		position: fixed;
		inset: 0;
		z-index: 90;
		background: rgb(0 0 0 / 0.5);
	}
	.wrap {
		position: fixed;
		inset: 0;
		z-index: 91;
		display: grid;
		place-items: center;
		padding: 24px;
		pointer-events: none;
	}
	.box {
		display: flex;
		flex-direction: column;
		align-items: center;
		gap: 10px;
		width: 100%;
		max-width: 340px;
		padding: 24px 20px 14px;
		border-radius: 24px;
		background: var(--cell, var(--bg));
		box-shadow: var(--shadow-2);
		text-align: center;
		pointer-events: auto;
	}
	h2 {
		margin: 4px 0 0;
		font-size: 20px;
		font-weight: 700;
		letter-spacing: -0.03em;
	}
	p {
		margin: 0;
		font-size: 14px;
		line-height: 1.5;
	}
	.kick {
		color: var(--text-2);
		font-size: 13px;
	}
	.link {
		display: inline;
		padding: 0;
		color: var(--accent);
		font: inherit;
		font-weight: 700;
		text-decoration: underline;
		text-underline-offset: 3px;
	}
	.how {
		width: 100%;
		padding: 12px 14px;
		border-radius: 14px;
		background: var(--row);
		text-align: left;
	}
	.how-t {
		font-weight: 700;
	}
	.how ul {
		margin: 6px 0 0;
		padding-left: 18px;
		font-size: 13px;
		line-height: 1.7;
		color: var(--text-2);
	}
	.have {
		margin-top: 2px;
		color: var(--text-2);
	}
	.btn {
		margin-top: 6px;
	}
	.later {
		min-height: 44px;
		color: var(--text-2);
		font-size: 15px;
	}
</style>
