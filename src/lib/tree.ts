import { rpc } from './rpc';
import { DEV_SERVER } from './devServer';
import { S } from './state.svelte';

/**
 * 내 트리에 편지를 달아줘 (Phase 113) — 화면을 열 때 한 번 읽고, 쓰기는 누를 때만.
 * 개발자 서버에서는 미리 보기로 부른다 (Phase 119 — 관리자 · 개발자는 이벤트 시작 전에도 보인다).
 */
export type Skin = 'pine' | 'snow' | 'night';
/** name — 쓴 사람이 적은 이름 (Phase 125, 선택). 편지가 열린 뒤 주인에게만 온다 */
export type Note = { id?: number; alias: string; ornament: string; at?: string; body?: string | null; name?: string | null };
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
export type AddStatus = 'ok' | 'not_found' | 'own' | 'closed' | 'not_eligible' | 'daily_limit' | 'bad_ornament' | 'not_enough_cookies' | 'empty' | 'too_long' | 'busy';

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
export const NAME_MAX = 20;
export const DAILY_MAX = 3;

/** 개발자 서버면 미리 보기로 부른다 — 트리 · 미션 · 상점이 같이 쓴다 (Phase 119) */
export const pv: { p_preview?: true } = DEV_SERVER ? { p_preview: true } : {};
export const fetchMyTree = () => rpc<MyTree>('tree_mine', pv);
export const saveTree = (skin: Skin) => rpc<{ status: 'ok' | 'bad_skin' | 'closed'; token?: string }>('tree_save', { p_skin: skin, ...pv });
export const viewTree = (token: string) => rpc<TreeView>('tree_view', { p_token: token, ...pv });
export const addNote = (token: string, ornament: string, body: string, name: string) =>
	rpc<{ status: AddStatus; cookies?: number }>('tree_note_add', { p_token: token, p_ornament: ornament, p_body: body, p_name: name, ...pv });
/** 로그인 없이 달기 (Phase 124) — 무료 장식만. 하루 3통은 이 브라우저의 무작위 번호로 센다 */
export const addGuestNote = (token: string, ornament: string, body: string, name: string) =>
	rpc<{ status: AddStatus; cookies?: number }>('tree_note_add_guest', { p_token: token, p_ornament: ornament, p_body: body, p_name: name, p_guest: guestId() });
let guestKey: string | null = null;
function guestId() {
	if (guestKey) return guestKey;
	try {
		guestKey = localStorage.getItem('tree-guest');
		if (!guestKey) localStorage.setItem('tree-guest', (guestKey = crypto.randomUUID()));
	} catch {
		guestKey ??= crypto.randomUUID(); // 저장을 막은 브라우저 — 이 화면이 떠 있는 동안만
	}
	return guestKey;
}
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

/** 익명편지 탭(/letters)이 편지함 대신 내 트리인가 — ?mail · 알림에서 온 편지(?take)는 편지함 */
export const treeTab = (url: URL) => xmasActive() && !url.searchParams.has('mail') && !url.searchParams.has('take');

/** 편지함 주소 — 이벤트 중에는 /letters 가 트리라서 (알림에서 온 편지 꺼내기 · 보낸 뒤 · 버린 뒤) */
export const mailbox = () => (xmasActive() ? '/letters?mail=1' : '/letters');

/** 친구 트리 둘러보기 (Phase 121) — 실명 · 이름순 20명씩 */
export type TreeCard = { token: string; name: string; grade: number | null; skin: Skin; count: number };
export const browseTrees = (q: string, offset: number) =>
	rpc<{ status: 'ok' | 'closed'; trees?: TreeCard[] }>('tree_browse', { p_q: q, p_offset: offset, ...pv });

export const treeLink = (origin: string, token: string) => `${origin}/t/${token}`;
/** 둘러보기 카드에 그릴 장식 — 편지 수만큼 (내용 · 이름 없이, 한 쪽 12개까지) */
export const previewNotes = (count: number): Note[] => Array.from({ length: Math.min(count, 12) }, (_, i) => ({ alias: '', ornament: ORNAMENTS[i % ORNAMENTS.length].code }));

/** 쿠키가 바뀐 대답을 받으면 프로필의 쿠키 수도 같이 (미션 받기 · 상점 · 유료 장식) — 다시 묻지 않는다 */
export function syncCookies(n: number | null | undefined) {
	if (n != null && S.profile) S.profile.cookies = n;
}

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
			busy: '지금은 편지가 많이 몰렸어요. 나중에 다시 달아 주세요',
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
/** "D-3" · 당일은 "D-DAY" — 내 트리 · 친구 트리 · 배너가 같은 글 */
export const dDayText = (openAt: string | null | undefined, now: number) => {
	const d = openAt ? dDay(openAt, now) : 0;
	return d === 0 ? 'D-DAY' : `D-${d}`;
};
