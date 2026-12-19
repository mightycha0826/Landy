<script lang="ts">
	/**
	 * 친구 트리 (Phase 113) — 링크(/t/토큰)로 들어온다. 장식과 익명 이름만 보이고 편지 내용은 주인만 크리스마스에 본다.
	 * "편지 달기" → 장식 고르기(기본 무료 · 고급 20쿠키) → 300자 → 달기. 한 트리에 하루 3통. 내 트리면 /tree 로.
	 */
	import { goto } from '$app/navigation';
	import { page } from '$app/state';
	import BackButton from '$lib/ui/BackButton.svelte';
	import Sheet from '$lib/ui/Sheet.svelte';
	import XmasTree from '$lib/ui/XmasTree.svelte';
	import Ornament from '$lib/ui/Ornament.svelte';
	import { S, errMsg, toast } from '$lib/state.svelte';
	import { DAILY_MAX, NOTE_MAX, ORNAMENTS, addError, addNote, dDay, viewTree, type TreeView } from '$lib/tree';

	const token = $derived(page.params.token ?? '');
	let data = $state<TreeView | null>(null);
	let failed = $state(false);
	let writing = $state(false);
	let orn = $state('ball');
	let body = $state('');
	let busy = $state(false);

	async function load() {
		try {
			const d = await viewTree(token);
			if (d.status === 'ok' && d.own) return void goto('/tree', { replaceState: true });
			data = d;
		} catch {
			failed = true;
		}
	}
	$effect(() => {
		if (token) void load();
	});

	const price = $derived(ORNAMENTS.find((o) => o.code === orn)?.price ?? 0);
	const left = $derived(DAILY_MAX - (data?.today ?? 0));
	const days = $derived(data?.open_at ? dDay(data.open_at, S.now) : 0);

	async function send() {
		if (busy) return;
		if (!body.trim()) return toast('편지를 적어 주세요');
		busy = true;
		try {
			const r = await addNote(token, orn, body);
			if (r.status === 'ok') {
				writing = false;
				body = '';
				toast('편지를 달았어요. 크리스마스에 열려요');
				await load();
			} else toast(addError(r.status));
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = false;
		}
	}
</script>

<div class="topbar">
	<BackButton href="/tree" history />
	<span class="title">친구 트리</span>
</div>

<div class="page xt">
	{#if failed}
		<p class="muted center">트리를 불러오지 못했어요</p>
	{:else if !data}
		<p class="sr-only">불러오는 중…</p>
		<i class="skeleton big" aria-hidden="true"></i>
	{:else if data.status === 'not_found'}
		<p class="muted center">트리를 찾지 못했어요. 링크를 다시 확인해 주세요</p>
	{:else if data.status === 'closed'}
		<p class="muted center">크리스마스 이벤트 기간이 아니에요</p>
	{:else}
		<div class="head">
			<h1>{data.owner}님의 트리</h1>
			<p class="muted">편지 <b class="num">{data.notes?.length ?? 0}</b>개 · 크리스마스에 열려요{days > 0 ? ` · D-${days}` : ''}</p>
		</div>
		<XmasTree skin={data.skin ?? 'pine'} notes={data.notes ?? []} />
		{#if left > 0}
			<button class="btn" onclick={() => (writing = true)}>편지 달기</button>
			<p class="muted center-s">익명으로 달려요 · 오늘 이 트리에 {left}통 더 달 수 있어요</p>
		{:else}
			<p class="muted center-s">오늘은 이 트리에 {DAILY_MAX}통을 다 달았어요. 내일 또 달아 주세요</p>
		{/if}
	{/if}
</div>

{#if writing && data}
	<Sheet onclose={() => !busy && (writing = false)} label="편지 달기">
		<div class="sheet">
			<h2>장식을 골라요</h2>
			<div class="orns" role="radiogroup" aria-label="장식">
				{#each ORNAMENTS as o (o.code)}
					<button class="o" class:on={orn === o.code} role="radio" aria-checked={orn === o.code} onclick={() => (orn = o.code)}>
						<Ornament code={o.code} size={34} />
						<span class="ol">{o.label}</span>
						<span class="op">{o.price ? `${o.price}쿠키` : '무료'}</span>
					</button>
				{/each}
			</div>
			{#if price}<p class="muted small">가진 쿠키 <b class="num">{data.cookies ?? 0}개</b></p>{/if}
			<textarea class="field" bind:value={body} maxlength={NOTE_MAX} rows="5" placeholder="크리스마스에 열릴 편지를 적어 주세요" aria-label="편지"></textarea>
			<p class="count num">{body.length}/{NOTE_MAX}</p>
			<button class="btn" onclick={send} disabled={busy || !body.trim()} aria-busy={busy}>{busy ? '다는 중' : price ? `${price}쿠키로 달기` : '달기'}</button>
		</div>
	</Sheet>
{/if}

<style>
	.xt {
		gap: 14px;
		padding-top: 12px;
	}
	.center {
		margin: 40px auto;
		text-align: center;
	}
	.center-s {
		margin: 0;
		text-align: center;
		font-size: 13px;
	}
	.big {
		height: 420px;
		border-radius: 24px;
	}
	h1 {
		margin: 0;
		font-size: 22px;
		font-weight: 700;
		letter-spacing: -0.03em;
	}
	h2 {
		margin: 0;
		font-size: 18px;
		font-weight: 650;
	}
	.head {
		display: flex;
		flex-direction: column;
		gap: 4px;
	}
	.muted {
		margin: 0;
		font-size: 14px;
	}
	.small {
		font-size: 13px;
	}
	.sheet {
		display: flex;
		flex-direction: column;
		gap: 10px;
		padding: 16px var(--pad) 8px;
	}
	.orns {
		display: grid;
		grid-template-columns: repeat(4, 1fr);
		gap: 8px;
	}
	.o {
		display: flex;
		flex-direction: column;
		align-items: center;
		gap: 2px;
		padding: 8px 2px;
		border: 2px solid transparent;
		border-radius: 14px;
		background: var(--row);
	}
	.o.on {
		border-color: #1f7a3a;
	}
	.ol {
		font-size: 12px;
		font-weight: 650;
	}
	.op {
		font-size: 11px;
		color: var(--text-2);
	}
	textarea {
		width: 100%;
		resize: none;
	}
	.count {
		margin: -4px 0 0;
		text-align: right;
		font-size: 12px;
		color: var(--text-2);
	}
</style>
