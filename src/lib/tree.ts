import { rpc } from './rpc';
import { DEV_SERVER } from './devServer';
import { S } from './state.svelte';

/**
 * 내 트리에 편지를 달아줘 (Phase 113) — 화면을 열 때 한 번 읽고, 쓰기는 누를 때만.
 * 개발자 서버에서는 미리 보기로 부른다 (Phase 119 — 관리자 · 개발자는 이벤트 시작 전에도 보인다).
 */
export type Skin = 'pine' | 'snow' | 'night';
export type Note = { id?: number; alias: string; ornament: string; at?: string; body?: string | null };
export type MyTree = {
	active: boolean;
	open_at?: string;
	opened?: boolean;
	server_now?: string;
	tree?: { token: string; skin: Skin; notes: Note[] } | null;
};
export type TreeView = {
	status: 'ok' | 'not_found' | 'closed';
	own?: boolean;
	owner?: string;
	skin?: Skin;
	open_at?: string;
	cookies?: number;
	today?: number;
	notes?: Note[];
};
export type AddStatus = 'ok' | 'not_found' | 'own' | 'closed' | 'not_eligible' | 'daily_limit' | 'bad_ornament' | 'not_enough_cookies' | 'empty' | 'too_long';

export const SKINS: { code: Skin; label: string }[] = [
	{ code: 'pine', label: '초록 숲' },
	{ code: 'snow', label: '눈 덮인' },
	{ code: 'night', label: '별밤' }
];
/** 장식 — 기본 4종 무료, 고급 3종 20쿠키 (DB private.tree_ornaments 와 같다) */
export const ORNAMENTS: { code: string; label: string; price: number }[] = [
	{ code: 'ball', label: '빨간 구슬', price: 0 },
	{ code: 'bell', label: '금종', price: 0 },
	{ code: 'candy', label: '사탕 지팡이', price: 0 },
	{ code: 'sock', label: '양말', price: 0 },
	{ code: 'glass', label: '유리 구슬', price: 20 },
	{ code: 'star', label: '별', price: 20 },
	{ code: 'gift', label: '선물 상자', price: 20 }
];
export const NOTE_MAX = 300;
export const DAILY_MAX = 3;

const pv = DEV_SERVER ? { p_preview: true } : {};
export const fetchMyTree = () => rpc<MyTree>('tree_mine', pv);
export const saveTree = (skin: Skin) => rpc<{ status: 'ok' | 'bad_skin' | 'closed'; token?: string }>('tree_save', { p_skin: skin, ...pv });
export const viewTree = (token: string) => rpc<TreeView>('tree_view', { p_token: token, ...pv });
export const addNote = (token: string, ornament: string, body: string) =>
	rpc<{ status: AddStatus; cookies?: number }>('tree_note_add', { p_token: token, p_ornament: ornament, p_body: body, ...pv });
export const hideNote = (id: number) => rpc<boolean>('tree_note_hide', { p_id: id });
/** 받은 트리 편지 신고 (Phase 120) — 그 편지는 숨고 보낸 사람은 차단된다 */
export const reportNote = (id: number, reason: string, note: string) =>
	rpc<{ status: 'ok' | 'already' | 'not_found' }>('tree_note_report', { p_id: id, p_reason: reason, p_note: note });

/** 크리스마스 이벤트 중인가 — 설정에 실린 기간으로 (요청 없이). 개발자 서버의 관리자 · 개발자는 미리 보기로 늘 (Phase 119) */
export function xmasActive() {
	if (DEV_SERVER && S.devAccess) return true;
	const s = S.settings;
	if (!s?.xmas_from || !s.xmas_until) return false;
	return S.now >= Date.parse(s.xmas_from) && S.now < Date.parse(s.xmas_until);
}

/** 친구 트리 둘러보기 (Phase 121) — 실명 · 이름순 20명씩 */
export type TreeCard = { token: string; name: string; grade: number | null; skin: Skin; count: number };
export const browseTrees = (q: string, offset: number) =>
	rpc<{ status: 'ok' | 'closed'; trees?: TreeCard[] }>('tree_browse', { p_q: q, p_offset: offset, ...pv });

export const treeLink = (origin: string, token: string) => `${origin}/t/${token}`;
/** 붙여 넣은 링크 · 글에서 트리 토큰을 찾는다 */
export const tokenIn = (text: string) => text.match(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i)?.[0].toLowerCase() ?? null;

export function addError(s: AddStatus) {
	return (
		{
			not_found: '트리를 찾지 못했어요',
			own: '내 트리에는 달 수 없어요',
			closed: '크리스마스 이벤트 기간이 아니에요',
			not_eligible: '지금은 편지를 달 수 없어요',
			daily_limit: `한 트리에는 하루 ${DAILY_MAX}통까지 달 수 있어요`,
			bad_ornament: '장식을 다시 골라 주세요',
			not_enough_cookies: '쿠키가 모자라요',
			empty: '편지를 적어 주세요',
			too_long: `편지는 ${NOTE_MAX}자까지예요`
		} as Record<string, string>
	)[s] ?? '다시 시도해 주세요';
}

/** 공개까지 남은 날 — 한국 날짜 기준 D-n (0 이면 오늘) */
export function dDay(openAt: string, now: number) {
	const day = (t: number) => Math.floor((t + 9 * 3600_000) / 86_400_000);
	return Math.max(0, day(new Date(openAt).getTime()) - day(now));
}
