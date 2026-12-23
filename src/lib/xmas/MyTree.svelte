<script lang="ts">
	/**
	 * 내 트리 (Phase 113 · 121) — 익명편지 탭(이벤트 기간)과 /tree 가 같이 쓴다.
	 * 처음이면 모양을 골라 만들고, 있으면 달린 장식 · 받은 편지 수 · 크리스마스까지 D-day · 스토리에 공유하기 · 친구 트리 둘러보기(/trees).
	 * 12/25(트리 공개 시각) 전에는 나도 편지 내용을 못 본다 — 서버가 본문을 빼고 준다. 공개 뒤에는 장식을 눌러 읽고, 숨기거나 신고한다.
	 */
	import Sheet from '$lib/ui/Sheet.svelte';
	import XmasTree from '$lib/ui/XmasTree.svelte';
	import ReportPicker from '$lib/ui/ReportPicker.svelte';
	import { storyImage } from './storyImage';
	import type { ReportReason } from '$lib/chat/types';
	import { S, errMsg, toast } from '$lib/state.svelte';
	import { SKINS, dDayText, fetchMyTree, hideNote, reportNote, saveTree, treeLink, type MyTree, type Note, type Skin } from '$lib/tree';

	let data = $state<MyTree | null>(null);
	let failed = $state(false);
	let pick = $state<Skin>('pine');
	let busy = $state(false);
	let skinOpen = $state(false);
	let reading = $state<Note | null>(null);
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

	// ── 스토리에 공유하기 — 그림을 미리 만들어 창에 보여 주고, 누르면 링크를 복사하며 공유 창을 연다 ──
	// (누른 뒤에 그리면 아이폰이 공유 창을 막는다. 주소만 넘기면 인스타 스토리가 받지 않는다)
	let treeEl = $state<HTMLElement>();
	let story = $state<{ file: File | null; src: string } | null>(null);

	async function openStory() {
		const el = treeEl?.querySelector<HTMLElement>('.tree');
		if (!el || story) return;
		story = { file: null, src: '' };
		try {
			const file = await storyImage(el);
			if (story) story = { file, src: URL.createObjectURL(file) };
		} catch {
			story = null;
			toast('이미지를 만들지 못했어요. 다시 눌러 주세요');
		}
	}
	function closeStory() {
		if (story?.src) URL.revokeObjectURL(story.src);
		story = null;
	}
	async function shareStory() {
		if (!tree || !story?.file) return;
		const { file, src } = story;
		// 기다리지 않는다 — 기다리면 공유 창을 여는 "누름"이 끝난 것으로 친다
		void navigator.clipboard?.writeText(treeLink(location.origin, tree.token)).then(() => toast('링크를 복사했어요'), () => {});
		if (navigator.canShare?.({ files: [file] })) {
			await navigator.share({ files: [file] }).catch(() => {}); // 공유 창을 닫음
		} else {
			// 그림 공유가 안 되는 브라우저 — 저장
			const a = document.createElement('a');
			a.href = src;
			a.download = file.name;
			a.click();
		}
	}

	async function share() {
		if (!tree) return;
		const url = treeLink(location.origin, tree.token);
		// 익명 닉네임은 넣지 않는다 — 트리는 실명으로 찾아오므로 (Phase 121)
		const text = '내 트리에 크리스마스 편지를 달아 줘!';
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

</script>

<div class="page xt">
	{#if failed}
		<p class="muted center">트리를 불러오지 못했어요</p>
	{:else if !data}
		<p class="sr-only">불러오는 중…</p>
		<i class="skeleton big" aria-hidden="true"></i>
	{:else if !data.active}
		<p class="muted center">크리스마스 이벤트 기간이 아니에요</p>
	{:else if !tree}
		<h1 class="mk">내 트리 만들기</h1>
		<p class="muted">친구들이 내 트리에 익명 편지를 달아 줘요. 편지는 크리스마스에 열려요.</p>
		{@render skins()}
		<button class="btn xm-red" onclick={save} disabled={busy} aria-busy={busy}>{busy ? '만드는 중' : '이 모양으로 만들기'}</button>
	{:else}
		<div class="xm-head">
			<p class="xm-kicker">MERRY CHRISTMAS</p>
			<h1>편지 <span class="num">{tree.notes.length}</span>통이 도착했어요</h1>
			<p class="muted">
				{#if data.opened}장식을 눌러 편지를 읽어 보세요{:else}<span class="xm-dday num">{dDayText(data.open_at, S.now)}</span>크리스마스에 열려요{/if}
			</p>
		</div>
		<div bind:this={treeEl}><XmasTree skin={tree.skin} notes={tree.notes} onpick={open} /></div>
		<a class="btn xm-green" href="/trees">다른 친구 트리 꾸미러 가기</a>
		<div class="duo">
			<button class="btn-ghost" onclick={openStory}>스토리에 공유하기</button>
			<button class="btn-ghost" onclick={() => (skinOpen = true)}>모양 바꾸기</button>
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

{#if story}
	<Sheet onclose={closeStory} label="스토리에 공유하기">
		<div class="sheet">
			<h2>스토리에 공유하기</h2>
			<div class="story">
				{#if story.src}<img src={story.src} alt="내 트리 스토리 이미지" />{:else}<i class="skeleton" aria-hidden="true"></i>{/if}
				<ol>
					<li>아래 단추를 누르고 <b>인스타그램</b>의 스토리를 골라요</li>
					<li>스토리에서 스티커의 <b>링크</b>를 골라요</li>
					<li>복사된 내 트리 링크를 <b>붙여 넣어요</b></li>
				</ol>
			</div>
			<button class="btn xm-red" onclick={shareStory} disabled={!story.file}>링크 복사하고 공유하기</button>
			<button class="btn-ghost" onclick={share}>링크만 보내기</button>
		</div>
	</Sheet>
{/if}

{#if skinOpen}
	<Sheet onclose={() => (skinOpen = false)} label="트리 모양 바꾸기">
		<div class="sheet">
			<h2>트리 모양 바꾸기</h2>
			{@render skins()}
			<button class="btn xm-red" onclick={save} disabled={busy} aria-busy={busy}>바꾸기</button>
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
				{#if reading.name}
					<h2>{reading.name}</h2>
					<p class="from">{reading.alias} · 쓴 사람이 적은 이름이에요</p>
				{:else}
					<p class="from">익명 · {reading.alias}</p>
				{/if}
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
	.mk {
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
	.duo {
		display: grid;
		grid-template-columns: 1fr 1fr;
		gap: 8px;
	}
	.duo .btn-ghost {
		height: 48px;
		font-size: 15px;
	}
	.muted {
		margin: 0;
		font-size: 14px;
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
		border-color: var(--xm-green);
	}
	.sheet {
		display: flex;
		flex-direction: column;
		gap: 12px;
		padding: 16px var(--pad) 8px;
	}
	.story {
		display: grid;
		grid-template-columns: 112px 1fr;
		align-items: center;
		gap: 16px;
	}
	.story img,
	.story i {
		display: block;
		width: 112px;
		aspect-ratio: 9 / 16;
		border-radius: 12px;
	}
	.story ol {
		display: grid;
		gap: 10px;
		margin: 0;
		padding-left: 20px;
		font-size: 14px;
		line-height: 1.5;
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
