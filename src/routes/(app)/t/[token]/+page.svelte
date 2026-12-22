<script lang="ts">
	/**
	 * 친구 트리 (Phase 113) — 링크(/t/토큰)로 들어온다. 장식과 익명 이름만 보이고 편지 내용은 주인만 크리스마스에 본다.
	 * 설치 · 로그인 전인 손님(인스타 링크)도 트리는 본다 — 이름 없이 장식만, 편지 달기는 앱으로 안내 (Phase 123).
	 * "편지 달기" → 장식 고르기(기본 무료 · 고급 20쿠키) → 300자 → 달기. 한 트리에 하루 3통. 내 트리면 /tree 로.
	 */
	import { goto } from '$app/navigation';
	import { page } from '$app/state';
	import BackButton from '$lib/ui/BackButton.svelte';
	import Sheet from '$lib/ui/Sheet.svelte';
	import XmasTree from '$lib/ui/XmasTree.svelte';
	import Ornament from '$lib/ui/Ornament.svelte';
	import CookieAmount from '$lib/xmas/CookieAmount.svelte';
	import { S, UI, errMsg, toast } from '$lib/state.svelte';
	import { DAILY_MAX, NOTE_MAX, ORNAMENTS, addError, addNote, dDayText, syncCookies, viewTree, type TreeView } from '$lib/tree';

	const token = $derived(page.params.token ?? '');
	const guest = $derived(!UI.standalone || !S.session);
	let data = $state<TreeView | null>(null);
	let failed = $state(false);
	let writing = $state(false);
	let orn = $state('ball');
	let body = $state('');
	let busy = $state(false);

	async function load() {
		try {
			const d = await viewTree(token);
			if (d.status === 'ok' && d.own && !guest) return void goto('/letters', { replaceState: true });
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

	/** 손님 — 브라우저면 설치 안내로, 앱인데 로그인 전이면 로그인하고 이 트리로 돌아온다 */
	function join() {
		if (UI.standalone) UI.afterLogin = page.url.pathname;
		void goto(UI.standalone ? '/login' : '/install');
	}

	async function send() {
		if (busy) return;
		if (!body.trim()) return toast('편지를 적어 주세요');
		busy = true;
		try {
			const r = await addNote(token, orn, body);
			syncCookies(r.cookies);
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
	{#if guest}<span class="wordmark">Landy</span>{:else}<BackButton href="/trees" history />
	<span class="title">친구 트리</span>{/if}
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
		<div class="xm-head">
			<p class="xm-kicker">MERRY CHRISTMAS</p>
			<h1>{data.owner ? `${data.owner}님의` : '친구의'} 트리</h1>
			<p class="muted"><span class="xm-dday num">{dDayText(data.open_at, S.now)}</span>편지 <b class="num">{data.notes?.length ?? 0}</b>통 · 크리스마스에 열려요</p>
		</div>
		<XmasTree skin={data.skin ?? 'pine'} notes={data.notes ?? []} />
		{#if guest}
			<button class="btn xm-red" onclick={join}>나도 편지 달기</button>
			<p class="muted center-s">편지는 랜디 앱에서 로그인하고 달 수 있어요</p>
		{:else if left > 0}
			<button class="btn xm-red" onclick={() => (writing = true)}>편지 달기</button>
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
						<span class="op">{#if o.price}<CookieAmount n={o.price} size={13} />{:else}무료{/if}</span>
					</button>
				{/each}
			</div>
			{#if price}<p class="muted small have">가진 쿠키 <CookieAmount n={data.cookies ?? 0} size={14} /></p>{/if}
			<textarea class="field" bind:value={body} maxlength={NOTE_MAX} rows="5" placeholder="크리스마스에 열릴 편지를 적어 주세요" aria-label="편지"></textarea>
			<p class="count num">{body.length}/{NOTE_MAX}</p>
			<button class="btn xm-red" onclick={send} disabled={busy || !body.trim()} aria-busy={busy}>{#if busy}다는 중{:else if price}<CookieAmount n={price} size={18} /> 로 달기{:else}달기{/if}</button>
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
	h2 {
		margin: 0;
		font-size: 18px;
		font-weight: 650;
	}
	.have {
		display: flex;
		align-items: center;
		gap: 6px;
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
		border-color: var(--xm-red);
		background: color-mix(in srgb, var(--xm-red) 8%, var(--row));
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
