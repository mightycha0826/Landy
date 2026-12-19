<script lang="ts">
	/**
	 * 오늘의 크리스마스 미션 (Phase 110) — 프로필 이름 카드 아래 한 줄. 이벤트 기간에만 보이고, 누르면 미션 창.
	 * 미션은 날마다 3개(한국 날짜), 하나 10쿠키 · 셋 다 하면 +20. 트리 공개 날 출석 +100, 기간에 가입하면 +50.
	 * 프로필을 열 때 한 번만 묻고(my_missions), 받기는 그 대답으로 이 자리에서 고친다 — 다시 묻지 않는다.
	 * 묻지 못했거나(DB 가 Phase 110 전 등) 기간이 아니면 줄 자체를 그리지 않는다.
	 * 개발자 서버에서는 미리 보기로 묻는다 (Phase 119) — 관리자 · 개발자는 시작 전에도 보이고 "미리 보기" 표시.
	 */
	import Sheet from './Sheet.svelte';
	import { rpc } from '$lib/rpc';
	import { errMsg, toast } from '$lib/state.svelte';
	import { DEV_SERVER } from '$lib/devServer';

	type Mission = { code: string; title: string; desc: string; target: number; reward: number; progress: number; claimed: boolean };
	type Reward = { reward: number; claimed: boolean };
	type Missions = { active: boolean; preview?: boolean; cookies: number; missions?: Mission[]; bonus?: Reward; attend?: Reward | null; signup?: Reward | null };
	type Claim = { status: 'ok' | 'already' | 'not_done' | 'closed' | 'not_eligible' | 'bad_code'; reward?: number; cookies?: number };

	let m = $state<Missions | null>(null);
	let open = $state(false);
	let busy = $state<string | null>(null);

	$effect(() => {
		rpc<Missions>('my_missions', DEV_SERVER ? { p_preview: true } : undefined)
			.then((d) => (m = d))
			.catch(() => {});
	});

	const list = $derived(m?.missions ?? []);
	const done = $derived(list.filter((x) => x.progress >= x.target).length);
	const allDone = $derived(list.length > 0 && done === list.length);
	/** 받을 수 있는데 안 받은 보상이 있나 — 줄에 점 */
	const ready = $derived(
		!!m && (list.some((x) => x.progress >= x.target && !x.claimed) || (allDone && !m.bonus?.claimed) || (!!m.attend && !m.attend.claimed) || (!!m.signup && !m.signup.claimed))
	);

	async function claim(code: string) {
		if (!m || busy) return;
		busy = code;
		try {
			const r = await rpc<Claim>('mission_claim', DEV_SERVER ? { p_code: code, p_preview: true } : { p_code: code });
			if (r.status === 'ok' || r.status === 'already') {
				if (code === 'all' && m.bonus) m.bonus.claimed = true;
				else if (code === 'attend' && m.attend) m.attend.claimed = true;
				else if (code === 'signup' && m.signup) m.signup.claimed = true;
				else {
					const x = list.find((y) => y.code === code);
					if (x) x.claimed = true;
				}
				if (r.cookies != null) m.cookies = r.cookies;
				if (r.status === 'ok') toast(`쿠키 ${r.reward}개를 받았어요`);
			} else if (r.status === 'closed') {
				m.active = false;
				open = false;
				toast('크리스마스 이벤트가 끝났어요');
			} else toast(r.status === 'not_done' ? '아직 미션을 다 하지 않았어요' : r.status === 'not_eligible' ? '지금은 보상을 받을 수 없어요' : '다시 시도해 주세요');
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = null;
		}
	}
</script>

{#snippet take(code: string, r: Reward, can: boolean)}
	{#if r.claimed}
		<span class="got">받음</span>
	{:else}
		<button class="take" onclick={() => claim(code)} disabled={!can || !!busy} aria-busy={busy === code}>+{r.reward}</button>
	{/if}
{/snippet}

{#if m?.active}
	<!-- 내 트리 (Phase 113) — 미션과 같은 기간이라 따로 묻지 않는다 -->
	<div class="g-card mission">
		<a class="g-row" href="/tree">
			<span class="ico" aria-hidden="true">
				<svg viewBox="0 0 24 24" fill="none"><path d="M12 3l4 6h-2.5l3.5 5h-2.5l3.5 5H6l3.5-5H7l3.5-5H8z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" /><path d="M12 19v2.5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" /></svg>
			</span>
			<span class="label">내 트리{#if m.preview}<span class="pv">미리 보기</span>{/if}</span>
			<span class="count">편지 받기 · 달기</span>
			<svg class="g-chev" viewBox="0 0 8 14" aria-hidden="true"><path d="M1 1l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" /></svg>
		</a>
	</div>
	<!-- 쿠키 상점 (Phase 112) — 배경화면 · 프로필 테두리 -->
	<div class="g-card mission">
		<a class="g-row" href="/shop">
			<span class="ico" aria-hidden="true">
				<svg viewBox="0 0 24 24" fill="none"><path d="M4 9h16l-1.2 10.5a1.6 1.6 0 0 1-1.6 1.5H6.8a1.6 1.6 0 0 1-1.6-1.5z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" /><path d="M8.5 9V7a3.5 3.5 0 0 1 7 0v2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" /></svg>
			</span>
			<span class="label">쿠키 상점{#if m.preview}<span class="pv">미리 보기</span>{/if}</span>
			<span class="count">배경화면 · 테두리</span>
			<svg class="g-chev" viewBox="0 0 8 14" aria-hidden="true"><path d="M1 1l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" /></svg>
		</a>
	</div>
	<div class="g-card mission">
		<button class="g-row" onclick={() => (open = true)}>
			<span class="ico" aria-hidden="true">
				<svg viewBox="0 0 24 24" fill="none"><path d="M12 3l2.4 4.9 5.4.8-3.9 3.8.9 5.4L12 15.4l-4.8 2.5.9-5.4L4.2 8.7l5.4-.8z" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" /></svg>
			</span>
			<span class="label">오늘의 미션{#if m.preview}<span class="pv">미리 보기</span>{/if}{#if ready}<span class="dot" aria-label="받을 보상 있음"></span>{/if}</span>
			<span class="count num">{done}/{list.length} · 쿠키 {m.cookies}개</span>
			<svg class="g-chev" viewBox="0 0 8 14" aria-hidden="true"><path d="M1 1l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" /></svg>
		</button>
	</div>
{/if}

{#if open && m}
	<Sheet onclose={() => (open = false)} label="오늘의 미션">
		<div class="body">
			<h2>오늘의 크리스마스 미션</h2>
			{#if m.preview}<p class="pv-note">이벤트 시작 전 미리 보기예요 (운영진에게만). 받은 쿠키는 진짜로 쌓여요.</p>{/if}
			<p class="muted">미션은 매일 자정에 바뀌어요. 가진 쿠키 <b class="num">{m.cookies}개</b></p>
			<ul class="list">
				{#each list as x (x.code)}
					<li>
						<span class="mid">
							<span class="t">{x.title}</span>
							<span class="d">{x.desc}</span>
							<span class="bar" aria-hidden="true"><i style:width="{Math.min(100, (x.progress / x.target) * 100)}%"></i></span>
						</span>
						<span class="side">
							<span class="p num">{x.progress}/{x.target}</span>
							{@render take(x.code, x, x.progress >= x.target)}
						</span>
					</li>
				{/each}
				{#if m.bonus}
					<li class="extra">
						<span class="mid"><span class="t">세 개 모두 완료</span><span class="d">오늘 미션을 다 하면 보너스</span></span>
						<span class="side">{@render take('all', m.bonus, allDone)}</span>
					</li>
				{/if}
				{#if m.attend}
					<li class="extra">
						<span class="mid"><span class="t">크리스마스 출석</span><span class="d">트리가 열리는 날 들어오면</span></span>
						<span class="side">{@render take('attend', m.attend, true)}</span>
					</li>
				{/if}
				{#if m.signup}
					<li class="extra">
						<span class="mid"><span class="t">가입 선물</span><span class="d">크리스마스 기간에 처음 온 친구에게</span></span>
						<span class="side">{@render take('signup', m.signup, true)}</span>
					</li>
				{/if}
			</ul>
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
		background: #1f7a3a;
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
	.dot {
		display: inline-block;
		width: 7px;
		height: 7px;
		margin-left: 6px;
		border-radius: 50%;
		background: var(--danger, #e5484d);
		vertical-align: 2px;
	}
	.pv {
		margin-left: 6px;
		padding: 1px 6px;
		border-radius: 6px;
		background: var(--row);
		color: var(--text-2);
		font-size: 11px;
		font-weight: 700;
		vertical-align: 2px;
	}
	.pv-note {
		margin: 0;
		padding: 8px 12px;
		border-radius: 10px;
		background: var(--row);
		color: var(--text-2);
		font-size: 13px;
	}
	.count {
		color: var(--text-2);
		font-weight: 650;
	}
	.body {
		display: flex;
		flex-direction: column;
		gap: 8px;
		padding: 16px var(--pad) 8px;
	}
	h2 {
		margin: 0;
		font-size: 20px;
		font-weight: 650;
		letter-spacing: -0.03em;
	}
	.muted {
		margin: 0;
		font-size: 14px;
	}
	.list {
		display: flex;
		flex-direction: column;
		gap: 8px;
		margin: 6px 0 0;
		padding: 0;
		list-style: none;
	}
	li {
		display: flex;
		align-items: center;
		gap: 12px;
		padding: 12px 14px;
		border-radius: 14px;
		background: var(--row);
	}
	.mid {
		display: flex;
		flex: 1;
		flex-direction: column;
		gap: 3px;
		min-width: 0;
	}
	.t {
		font-size: 15px;
		font-weight: 650;
	}
	.d {
		font-size: 13px;
		color: var(--text-2);
	}
	.bar {
		height: 5px;
		margin-top: 4px;
		border-radius: 3px;
		background: var(--line);
		overflow: hidden;
	}
	.bar i {
		display: block;
		height: 100%;
		background: #1f7a3a;
	}
	.side {
		display: flex;
		flex: none;
		flex-direction: column;
		align-items: flex-end;
		gap: 6px;
	}
	.p {
		font-size: 12px;
		color: var(--text-2);
	}
	.take {
		min-width: 56px;
		height: 32px;
		padding: 0 12px;
		border-radius: 16px;
		background: #1f7a3a;
		color: #fff;
		font-size: 14px;
		font-weight: 700;
	}
	.take:disabled {
		background: var(--line);
		color: var(--text-2);
	}
	.got {
		font-size: 13px;
		font-weight: 650;
		color: var(--text-2);
	}
</style>
