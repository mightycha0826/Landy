<script lang="ts">
	/**
	 * 쿠키 상점 (Phase 112) — 크리스마스 배경화면(나에게만) · 프로필 테두리(대화 상대에게도). 1/1 까지 한정 판매, 산 것은 계속 쓴다.
	 * 화면을 열 때 한 번 묻고(shop_list), 사기 · 끼기는 누를 때만. 낀 것은 S.wallpaper · S.frame 에 바로 반영한다.
	 */
	import BackButton from '$lib/ui/BackButton.svelte';
	import Avatar from '$lib/ui/Avatar.svelte';
	import CookieAmount from '$lib/xmas/CookieAmount.svelte';
	import { rpc } from '$lib/rpc';
	import { DEV_SERVER } from '$lib/devServer';
	import { S, errMsg, toast } from '$lib/state.svelte';

	type Item = { code: string; kind: 'wallpaper' | 'frame' | 'title'; title: string; price: number; on_sale: boolean; owned: boolean; equipped: boolean };
	type Shop = { open: boolean; cookies: number; items: Item[] };
	type Buy = { status: 'ok' | 'owned' | 'not_enough_cookies' | 'sold_out' | 'not_found' | 'closed' | 'not_eligible'; cookies?: number };
	const pv = DEV_SERVER ? { p_preview: true } : {};

	let shop = $state<Shop | null>(null);
	let failed = $state(false);
	let busy = $state('');

	$effect(() => {
		rpc<Shop>('shop_list', pv)
			.then((d) => (shop = d))
			.catch(() => (failed = true));
	});

	/** 같은 종류는 하나만 낀다 — 화면 · 전역 상태를 함께 고친다 */
	function wear(it: Item, on: boolean) {
		if (!shop) return;
		for (const x of shop.items) if (x.kind === it.kind) x.equipped = on && x.code === it.code;
		if (it.kind === 'wallpaper') S.wallpaper = on ? it.code : null;
		else if (it.kind === 'frame') S.frame = on ? it.code : null;
		else S.title = on ? it.title.replace(/^칭호 · /, '') : null; // 칭호 (Phase 111)
	}

	async function buy(it: Item) {
		if (busy || !shop) return;
		busy = it.code;
		try {
			const r = await rpc<Buy>('shop_buy', { p_code: it.code, ...pv });
			if (r.cookies != null) shop.cookies = r.cookies;
			if (r.status === 'ok') {
				it.owned = true;
				wear(it, true);
				toast(`${it.title} — 사서 바로 꼈어요`);
			} else
				toast(
					{
						owned: '이미 가진 상품이에요',
						not_enough_cookies: '쿠키가 모자라요',
						sold_out: '판매가 끝났어요',
						not_found: '없는 상품이에요',
						closed: '상점이 아직 열리지 않았어요',
						not_eligible: '지금은 살 수 없어요'
					}[r.status]
				);
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = '';
		}
	}

	async function toggle(it: Item) {
		if (busy) return;
		busy = it.code;
		try {
			if (await rpc<boolean>('item_equip', { p_code: it.code, p_on: !it.equipped })) wear(it, !it.equipped);
		} catch (e) {
			toast(errMsg(e));
		} finally {
			busy = '';
		}
	}

	const groups = $derived(
		shop
			? [
					{ kind: 'wallpaper', title: '배경화면', note: '나에게만 보여요 · 홈 · 편지함 · 대화 뒤', items: shop.items.filter((i) => i.kind === 'wallpaper') },
					{ kind: 'frame', title: '프로필 테두리', note: '대화 상대도 내 프로필에서 봐요', items: shop.items.filter((i) => i.kind === 'frame') },
					{ kind: 'title', title: '칭호', note: '닉네임 옆에 붙어요 · 대화 상대와 익명 친구들에게 보여요', items: shop.items.filter((i) => i.kind === 'title') }
				]
			: []
	);
</script>

<div class="topbar">
	<BackButton href="/" history />
	<h1 class="title">쿠키 상점</h1>
</div>

<div class="page shop">
	{#if failed}
		<p class="muted center">상점을 불러오지 못했어요</p>
	{:else if !shop}
		<p class="sr-only">불러오는 중…</p>
		<i class="skeleton big" aria-hidden="true"></i>
	{:else if !shop.open}
		<p class="muted center">크리스마스 이벤트가 시작되면 열려요</p>
	{:else}
		<div class="hero">
			<p class="kicker">CHRISTMAS SHOP</p>
			<p class="bal"><CookieAmount n={shop.cookies} size={30} /></p>
			<p class="hs">크리스마스 한정 · 1월 1일까지 팔아요. 산 것은 그 뒤에도 계속 써요</p>
		</div>
		{#each groups as g (g.kind)}
			<section>
				<h2>{g.title}</h2>
				<p class="muted small">{g.note}</p>
				<div class="grid">
					{#each g.items as it (it.code)}
						<div class="g-card item" class:on={it.equipped}>
							{#if it.kind === 'wallpaper'}
								<span class="wp-swatch" data-wp={it.code} aria-hidden="true"></span>
							{:else if it.kind === 'title'}
								<span class="face" aria-hidden="true"><span class="tchip">{it.title.replace(/^칭호 · /, '')}</span></span>
							{:else}
								<span class="face" aria-hidden="true"><Avatar name={S.profile?.nickname ?? '나'} size={52} frame={it.code} /></span>
							{/if}
							<span class="name">{it.title}</span>
							{#if it.owned}
								<button class="btn-ghost sm" onclick={() => toggle(it)} disabled={!!busy} aria-pressed={it.equipped}>{it.equipped ? '끼는 중 · 빼기' : '끼기'}</button>
							{:else if it.on_sale}
								<button class="btn xm-red sm" onclick={() => buy(it)} disabled={!!busy || shop.cookies < it.price} aria-busy={busy === it.code} aria-label="쿠키 {it.price}개로 사기"><CookieAmount n={it.price} size={15} /></button>
							{:else}
								<span class="muted small">판매 끝</span>
							{/if}
						</div>
					{/each}
				</div>
			</section>
		{/each}
	{/if}
</div>

<style>
	.shop {
		gap: 18px;
		padding-top: 12px;
		padding-bottom: 32px;
	}
	.center {
		margin: 40px auto;
		text-align: center;
	}
	.big {
		height: 360px;
		border-radius: 24px;
	}
	.hero {
		position: relative;
		display: flex;
		flex-direction: column;
		gap: 6px;
		padding: 20px 18px;
		border-radius: 22px;
		overflow: hidden;
		color: #fff;
		background:
			radial-gradient(circle, rgb(255 255 255 / 0.5) 1px, transparent 1.6px) 0 0 / 34px 34px,
			radial-gradient(circle, rgb(255 255 255 / 0.3) 0.8px, transparent 1.3px) 17px 12px / 34px 34px,
			linear-gradient(135deg, var(--xm-night), #22346b);
	}
	.kicker {
		margin: 0;
		color: var(--xm-gold);
		font-size: 12px;
		font-weight: 800;
		letter-spacing: 0.14em;
	}
	.bal {
		margin: 0;
		font-size: 30px;
		font-weight: 800;
		letter-spacing: -0.02em;
	}
	.hs {
		margin: 0;
		font-size: 13px;
		opacity: 0.8;
	}
	h2 {
		margin: 0;
		font-size: 17px;
		font-weight: 700;
	}
	.muted {
		margin: 0;
		font-size: 14px;
	}
	.small {
		font-size: 13px;
	}
	.grid {
		display: grid;
		grid-template-columns: repeat(3, 1fr);
		gap: 10px;
		margin-top: 10px;
	}
	.item {
		display: flex;
		flex-direction: column;
		align-items: center;
		gap: 8px;
		margin: 0;
		padding: 10px 8px 12px;
		border: 2px solid transparent;
	}
	.item.on {
		border-color: var(--xm-green);
		box-shadow: 0 0 0 3px color-mix(in srgb, var(--xm-green) 18%, transparent);
	}
	.wp-swatch {
		width: 100%;
		aspect-ratio: 3 / 4;
		border-radius: 12px;
		border: 1px solid var(--line);
		background: var(--wp);
	}
	.face {
		display: grid;
		place-items: center;
		height: 86px;
	}
	.tchip {
		padding: 4px 10px;
		border-radius: 999px;
		background: color-mix(in srgb, var(--accent) 14%, transparent);
		color: var(--accent);
		font-size: 13px;
		font-weight: 700;
	}
	.name {
		font-size: 13px;
		font-weight: 650;
		text-align: center;
	}
	.sm {
		width: 100%;
		min-height: 36px;
		padding: 0 6px;
		font-size: 13px;
	}
</style>
