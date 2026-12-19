<script lang="ts">
	/**
	 * 내 트리 (Phase 113) — 처음이면 모양을 골라 만들고, 있으면 달린 장식 · 받은 편지 수 · 크리스마스까지 D-day · 링크 보내기.
	 * 12/25(트리 공개 시각) 전에는 나도 편지 내용을 못 본다 — 서버가 본문을 빼고 준다. 공개 뒤에는 장식을 눌러 읽고, 원하면 숨긴다.
	 * 친구가 보낸 링크를 붙여 넣으면 그 트리로 간다 (앱 안에서 열리지 않는 링크도).
	 */
	import { goto } from '$app/navigation';
	import BackButton from '$lib/ui/BackButton.svelte';
	import Sheet from '$lib/ui/Sheet.svelte';
	import XmasTree from '$lib/ui/XmasTree.svelte';
	import ReportPicker from '$lib/ui/ReportPicker.svelte';
	import type { ReportReason } from '$lib/chat/types';
	import { S, errMsg, toast } from '$lib/state.svelte';
	import { SKINS, dDay, fetchMyTree, hideNote, reportNote, saveTree, tokenIn, treeLink, type MyTree, type Note, type Skin } from '$lib/tree';

	let data = $state<MyTree | null>(null);
	let failed = $state(false);
	let pick = $state<Skin>('pine');
	let busy = $state(false);
	let skinOpen = $state(false);
	let reading = $state<Note | null>(null);
	let paste = $state('');
	let reporting = $state(false);
	let reason = $state<ReportReason | null>(null);
	let reportMemo = $state('');

	$effect(() => {
		fetchMyTree()
			.then((d) => {
				data = d;
				if (d.tree) pick = d.tree.skin;
			})
			.catch(() => (failed = true));
	});

	const tree = $derived(data?.tree ?? null);
	const days = $derived(data?.open_at ? dDay(data.open_at, S.now) : 0);

	async function save() {
		if (busy) return;
		busy = true;
		try {
			const r = await saveTree(pick);
			if (r.status === 'ok' && r.token && data) {
				data.tree = { token: r.token, skin: pick, notes: tree?.notes ?? [] };
				skinOpen = false;
				toast(tree ? '트리 모양을 바꿨어요' : '내 트리를 만들었어요');
			} else toast(r.status === 'closed' ? '크리스마스 이벤트 기간이 아니에요' : '다시 시도해 주세요');
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = false;
		}
	}

	async function share() {
		if (!tree) return;
		const url = treeLink(location.origin, tree.token);
		const text = `${S.profile?.nickname ?? ''}의 트리에 크리스마스 편지를 달아 줘! 랜디 앱에서 열어 봐`;
		try {
			if (navigator.share) await navigator.share({ title: '내 트리에 편지를 달아줘', text, url });
			else {
				await navigator.clipboard.writeText(`${text}\n${url}`);
				toast('링크를 복사했어요');
			}
		} catch {
			/* 공유 창을 닫음 */
		}
	}

	function open(n: Note) {
		if (!data?.opened) return toast('크리스마스에 열어 볼 수 있어요');
		reading = n;
	}

	async function hide() {
		const n = reading;
		if (!n?.id || busy || !tree) return;
		busy = true;
		try {
			if (await hideNote(n.id)) {
				tree.notes = tree.notes.filter((x) => x.id !== n.id);
				reading = null;
				toast('편지를 숨겼어요');
			}
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = false;
		}
	}

	function closeReading() {
		if (busy) return;
		reading = null;
		reporting = false;
		reason = null;
		reportMemo = '';
	}

	/** 받은 편지 신고 (Phase 120) — 그 편지는 내 트리에서 숨고, 보낸 사람은 차단된다 */
	async function report() {
		const n = reading;
		if (!n?.id || !reason || busy || !tree) return;
		busy = true;
		try {
			const r = await reportNote(n.id, reason, reportMemo);
			if (r.status !== 'not_found') {
				tree.notes = tree.notes.filter((x) => x.id !== n.id);
				busy = false;
				closeReading();
				toast('신고했어요. 보낸 사람은 차단돼요');
			} else toast('편지를 찾지 못했어요');
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = false;
		}
	}

	function visit() {
		const t = tokenIn(paste);
		if (!t) return toast('친구가 보낸 트리 링크를 붙여 넣어 주세요');
		void goto(`/t/${t}`);
	}
</script>

<div class="topbar">
	<BackButton href="/me" history />
	<span class="title">내 트리</span>
</div>

<div class="page xt">
	{#if failed}
		<p class="muted center">트리를 불러오지 못했어요</p>
	{:else if !data}
		<p class="sr-only">불러오는 중…</p>
		<i class="skeleton big" aria-hidden="true"></i>
	{:else if !data.active}
		<p class="muted center">크리스마스 이벤트 기간이 아니에요</p>
	{:else if !tree}
		<h1>내 트리 만들기</h1>
		<p class="muted">친구들이 내 트리에 익명 편지를 달아 줘요. 편지는 크리스마스에 열려요.</p>
		{@render skins()}
		<button class="btn" onclick={save} disabled={busy} aria-busy={busy}>{busy ? '만드는 중' : '이 모양으로 만들기'}</button>
	{:else}
		<div class="head">
			<h1>편지 <span class="num">{tree.notes.length}</span>개가 도착했어요</h1>
			<p class="muted">
				{#if data.opened}장식을 눌러 편지를 읽어 보세요{:else}크리스마스에 열려요 · <b class="num">{days === 0 ? '오늘' : `D-${days}`}</b>{/if}
			</p>
		</div>
		<XmasTree skin={tree.skin} notes={tree.notes} onpick={open} />
		<button class="btn" onclick={share}>내 트리 링크 보내기</button>
		<button class="btn-ghost" onclick={() => (skinOpen = true)}>트리 모양 바꾸기</button>

		<div class="g-card visit">
			<p class="vt">친구 트리에 편지 달기</p>
			<p class="muted small">친구가 보낸 트리 링크를 붙여 넣어요</p>
			<div class="row">
				<input class="field" bind:value={paste} placeholder="링크 붙여 넣기" aria-label="친구 트리 링크" />
				<button class="btn go" onclick={visit}>열기</button>
			</div>
		</div>
	{/if}
</div>

{#snippet skins()}
	<div class="skins" role="radiogroup" aria-label="트리 모양">
		{#each SKINS as s (s.code)}
			<button class="skin" class:on={pick === s.code} role="radio" aria-checked={pick === s.code} onclick={() => (pick = s.code)}>
				<XmasTree skin={s.code} small />
				<span>{s.label}</span>
			</button>
		{/each}
	</div>
{/snippet}

{#if skinOpen}
	<Sheet onclose={() => (skinOpen = false)} label="트리 모양 바꾸기">
		<div class="sheet">
			<h2>트리 모양 바꾸기</h2>
			{@render skins()}
			<button class="btn" onclick={save} disabled={busy} aria-busy={busy}>바꾸기</button>
		</div>
	</Sheet>
{/if}

{#if reading}
	<Sheet onclose={closeReading} label="트리 편지">
		{#if reporting}
			<ReportPicker bind:reason bind:note={reportMemo} omit={['catfish']} title="이 편지 신고하기" intro="운영진이 확인해요. 신고하면 이 편지는 내 트리에서 사라지고, 보낸 사람은 차단돼요." />
			<div class="sheet">
				<button class="btn" onclick={report} disabled={busy || !reason} aria-busy={busy}>신고하기</button>
				<button class="btn-ghost" onclick={() => (reporting = false)} disabled={busy}>취소</button>
			</div>
		{:else}
			<div class="sheet">
				<p class="from">익명 · {reading.alias}</p>
				<p class="body" data-wrap-free>{reading.body}</p>
				<button class="btn-ghost" onclick={hide} disabled={busy}>이 편지 숨기기</button>
				<button class="btn-text report" onclick={() => (reporting = true)} disabled={busy}>신고하기</button>
			</div>
		{/if}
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
		font-size: 20px;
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
	.skins {
		display: grid;
		grid-template-columns: repeat(3, 1fr);
		gap: 10px;
	}
	.skin {
		display: flex;
		flex-direction: column;
		align-items: center;
		gap: 6px;
		padding: 6px;
		border: 2px solid transparent;
		border-radius: 18px;
		background: none;
		font-size: 13px;
		font-weight: 650;
	}
	.skin.on {
		border-color: #1f7a3a;
	}
	.visit {
		display: flex;
		flex-direction: column;
		gap: 4px;
		padding: 14px;
	}
	.vt {
		margin: 0;
		font-weight: 650;
	}
	.row {
		display: flex;
		gap: 8px;
		margin-top: 6px;
	}
	.row .field {
		flex: 1;
		min-width: 0;
	}
	.go {
		width: auto;
		padding: 0 18px;
	}
	.sheet {
		display: flex;
		flex-direction: column;
		gap: 12px;
		padding: 16px var(--pad) 8px;
	}
	.from {
		margin: 0;
		font-size: 13px;
		font-weight: 650;
		color: var(--text-2);
	}
	.report {
		align-self: center;
		color: var(--danger);
	}
	.body {
		margin: 0;
		font-size: 16px;
		line-height: 1.6;
		white-space: pre-wrap;
		overflow-wrap: anywhere;
	}
</style>
