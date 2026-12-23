<script lang="ts">
	/**
	 * 친구 트리 (Phase 113) — 링크(/t/토큰)로 들어온다. 장식과 익명 이름만 보이고 편지 내용은 주인만 크리스마스에 본다.
	 * 설치 · 로그인 전인 손님(인스타 링크)도 트리를 보고(Phase 123 — 이름 없이 장식만) 무료 장식으로 편지를 단다(Phase 124).
	 * 손님이 달고 나면 "내 트리도 만들기" → 설치 · 가입.
	 * "편지 달기" → 장식 고르기(기본 무료 · 고급 20쿠키) → 300자 · 이름(선택) → 달기. 한 트리에 하루 3통. 내 트리면 /tree 로.
	 */
	import { goto } from '$app/navigation';
	import { page } from '$app/state';
	import { navigateFromOverlay } from '$lib/overlay.svelte';
	import BackButton from '$lib/ui/BackButton.svelte';
	import Sheet from '$lib/ui/Sheet.svelte';
	import XmasTree from '$lib/ui/XmasTree.svelte';
	import Ornament from '$lib/ui/Ornament.svelte';
	import CookieAmount from '$lib/xmas/CookieAmount.svelte';
	import { S, UI, errMsg, toast } from '$lib/state.svelte';
	import { DAILY_MAX, NAME_MAX, NOTE_MAX, ORNAMENTS, addError, addGuestNote, addNote, dDayText, syncCookies, viewTree, type TreeView } from '$lib/tree';

	const token = $derived(page.params.token ?? '');
	const guest = $derived(!UI.standalone || !S.session);
	let data = $state<TreeView | null>(null);
	let failed = $state(false);
	let writing = $state(false);
	/** 손님이 방금 달았다 — 가입 안내 창 · 아래 단추도 가입으로 */
	let sent = $state(false);
	let invite = $state(false);
	let orn = $state('ball');
	let body = $state('');
	/** 나는 누구인가요? (Phase 125) — 트리에는 익명 그대로, 편지를 열 때 주인에게만 */
	let who = $state('');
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

	// 로그인한 채 브라우저로 온 학생은 계정으로 단다
	const anon = $derived(!S.session);
	const ornaments = $derived(anon ? ORNAMENTS.filter((o) => !o.price) : ORNAMENTS);
	const price = $derived(ORNAMENTS.find((o) => o.code === orn)?.price ?? 0);
	const left = $derived(DAILY_MAX - (data?.today ?? 0));

	/** 내 트리도 만들기 — 브라우저면 설치 안내로, 앱인데 로그인 전이면 가입 · 로그인하고 내 트리로 */
	async function join() {
		if (UI.standalone) UI.afterLogin = '/letters';
		// 창이 떠 있으면 창의 뒤로가기 칸부터 걷고 옮긴다 (lib/overlay.svelte.ts)
		await navigateFromOverlay(UI.standalone ? '/login' : '/install?tree');
		invite = false;
	}

	async function send() {
		if (busy) return;
		if (!body.trim()) return toast('편지를 적어 주세요');
		busy = true;
		try {
			const r = await (anon ? addGuestNote : addNote)(token, orn, body, who);
			syncCookies(r.cookies);
			if (r.status === 'ok') {
				writing = false;
				body = '';
				if (guest) sent = invite = true;
				else toast('편지를 달았어요. 크리스마스에 열려요');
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
			{#if sent}
				<button class="btn xm-red" onclick={join}>내 트리도 만들기</button>
				<button class="btn-ghost" onclick={() => (writing = true)}>한 통 더 달기</button>
			{:else}
				<button class="btn xm-red" onclick={() => (writing = true)}>편지 달기</button>
				<p class="muted center-s">로그인 없이 익명으로 달려요</p>
			{/if}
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
				{#each ornaments as o (o.code)}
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
			<label class="who">
				<span>나는 누구인가요? <small class="muted">선택</small></span>
				<input class="field" bind:value={who} maxlength={NAME_MAX} placeholder="이름" autocomplete="off" aria-describedby="who-hint" />
			</label>
			<p class="muted hint" id="who-hint">트리에는 익명으로 달리고, 편지를 열면 이 이름이 보여요</p>
			<button class="btn xm-red" onclick={send} disabled={busy || !body.trim()} aria-busy={busy}>{#if busy}다는 중{:else if price}<CookieAmount n={price} size={18} /> 로 달기{:else}달기{/if}</button>
		</div>
	</Sheet>
{/if}

{#if invite}
	<Sheet onclose={() => (invite = false)} label="편지를 달았어요">
		<div class="sheet done">
			<Ornament code={orn} size={64} outline />
			<h2>편지를 달았어요</h2>
			<p class="muted">크리스마스에 열려요. 내 트리도 만들면<br />친구들이 나에게 익명 편지를 달아 줘요.</p>
			<button class="btn xm-red" onclick={join}>내 트리도 만들기</button>
			<p class="muted small">충남삼성고 학교 이메일로 가입해요</p>
		</div>
	</Sheet>
{/if}

<style>
	.done {
		align-items: center;
		text-align: center;
	}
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
		flex: none;
		width: 100%;
		height: 116px;
		padding: 14px 16px;
		resize: none;
	}
	.who {
		display: grid;
		gap: 6px;
		font-size: 14px;
		font-weight: 650;
	}
	.hint {
		margin: -4px 0 0;
		font-size: 12px;
	}
	.who small {
		font-size: 12px;
		font-weight: 400;
	}
	.count {
		margin: -4px 0 0;
		text-align: right;
		font-size: 12px;
		color: var(--text-2);
	}
</style>
