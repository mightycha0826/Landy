<script lang="ts">
	/**
	 * 칭호 (Phase 111) — 닉네임 옆 짧은 말, 하나만 단다. 대화 상대 카드 · 익명 친구들 카드 · 내 프로필에 보인다 (편지에는 없다).
	 * 줄을 누를 때만 묻는다(my_titles). 단 것은 S.title 에 바로 반영.
	 */
	import Sheet from './Sheet.svelte';
	import { rpc } from '$lib/rpc';
	import { S, errMsg, toast } from '$lib/state.svelte';

	type Title = { code: string; text: string; owned: boolean; equipped: boolean; how: string };
	let open = $state(false);
	let list = $state<Title[] | null>(null);
	let busy = $state(false);

	async function show() {
		open = true;
		try {
			list = await rpc<Title[]>('my_titles');
		} catch (e) {
			toast(errMsg(e));
			open = false;
		}
	}

	async function pick(t: Title | null) {
		if (busy || !list) return;
		busy = true;
		try {
			if (await rpc<boolean>('title_equip', { p_code: t?.code ?? null })) {
				for (const x of list) x.equipped = x.code === t?.code;
				S.title = t?.text ?? null;
			}
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = false;
		}
	}
</script>

<div class="g-card mission">
	<button class="g-row" onclick={show}>
		<span class="ico" aria-hidden="true">
			<svg viewBox="0 0 24 24" fill="none"><path d="M5 5.5h14v9.5l-7 4.5-7-4.5z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" /><path d="M9 10h6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" /></svg>
		</span>
		<span class="label">칭호</span>
		<span class="count">{S.title ?? '달지 않음'}</span>
		<svg class="g-chev" viewBox="0 0 8 14" aria-hidden="true"><path d="M1 1l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" /></svg>
	</button>
</div>

{#if open}
	<Sheet onclose={() => (open = false)} label="칭호">
		<div class="sheet">
			<h2>칭호</h2>
			<p class="muted">닉네임 옆에 하나만 달 수 있어요. 대화 상대와 익명 친구들에게 보여요</p>
			{#if !list}
				<i class="skeleton" style="height:160px;border-radius:16px" aria-hidden="true"></i>
			{:else}
				<ul>
					{#each list as t (t.code)}
						<li class:off={!t.owned}>
							<span class="chip">{t.text}</span>
							{#if t.owned}
								<button class="btn-ghost sm" onclick={() => pick(t.equipped ? null : t)} disabled={busy} aria-pressed={t.equipped}>{t.equipped ? '다는 중 · 떼기' : '달기'}</button>
							{:else}
								<span class="how">{t.how}</span>
							{/if}
						</li>
					{/each}
				</ul>
			{/if}
		</div>
	</Sheet>
{/if}

<style>
	.mission .g-row {
		gap: 12px;
		width: 100%;
	}
	.ico {
		display: grid;
		flex: none;
		place-items: center;
		width: 32px;
		height: 32px;
		border-radius: 50%;
		background: #b8862b;
		color: #fff;
	}
	.ico svg {
		width: 19px;
		height: 19px;
	}
	.label {
		flex: 1;
		text-align: left;
	}
	.count {
		color: var(--text-2);
		font-weight: 650;
	}
	.sheet {
		display: flex;
		flex-direction: column;
		gap: 10px;
		padding: 16px var(--pad) 12px;
	}
	h2 {
		margin: 0;
		font-size: 20px;
		font-weight: 700;
	}
	.muted {
		margin: 0;
		font-size: 14px;
	}
	ul {
		display: flex;
		flex-direction: column;
		gap: 8px;
		margin: 4px 0 0;
		padding: 0;
		list-style: none;
	}
	li {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 10px;
		min-height: 48px;
	}
	li.off .chip {
		opacity: 0.45;
	}
	.chip {
		padding: 4px 10px;
		border-radius: 999px;
		background: color-mix(in srgb, var(--accent) 14%, transparent);
		color: var(--accent);
		font-size: 14px;
		font-weight: 700;
	}
	.how {
		color: var(--text-2);
		font-size: 13px;
	}
	.sm {
		min-height: 36px;
		padding: 0 12px;
		font-size: 13px;
	}
</style>
