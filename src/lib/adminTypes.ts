import type { ReactionKey } from './chat/types';

export type ReportStatus = 'open' | 'reviewing' | 'actioned' | 'dismissed';
/** 계정 상태 (profiles.status) */
export type AccountStatus = 'active' | 'suspended' | 'banned';
type RoomStatus = 'pending' | 'active' | 'closed';
/** 같은 사람이 받은 다른 신고 한 줄 */
type ReportHistory = { id: string; created_at: string; reason: string; status: ReportStatus };
/** 처리 기록 — 신고 상세에만 */
type Handled = { handled_by: string | null; handled_at: string | null; action_note: string | null };

/** 신원 열람 결과 한 사람 — 탈퇴한 계정은 email 이 null, 명렬표에 없으면 name 이 null */
export type Identity = { email: string | null; name: string | null };

/** 채팅 · 편지 신고 목록의 공통 열 */
type ReportBase = {
	id: string;
	created_at: string;
	reason: string;
	note: string;
	status: ReportStatus;
	/** 로그인 없이 단 트리 편지(Phase 124)면 null */
	reported_id: string | null;
	/** AI 자동 감지(source = auto)면 null */
	reporter_id: string | null;
	source?: 'user' | 'auto';
	reported_30d: number;
	reported_status: AccountStatus | null;
};

export type ReportRow = ReportBase & { evidence_count: number };

export type ReportDetail = {
	report: ReportRow & Handled & { room_id: string };
	evidence: { ord: number; sender: 0 | 1 | 2; body: string; sent_at: string }[];
	reported: { status: string; strikes: number; suspended_until: string | null; gender: string; created_at: string } | null;
	history: ReportHistory[];
	reporter_filed: number;
	reporter_dismissed: number;
};

/**
 * 운영 콘솔 개요 (admin_overview, Phase 96) — 첫 화면 한 번의 요청. 칸마다 내 권한만큼만 채워진다 (없는 권한은 null).
 * days = 한국 날짜로 오늘까지 14일, 오래된 날부터.
 */
export type Overview = {
	now: string;
	todo: { chat_reports: number | null; letter_reports: number | null; reviewing: number | null; inquiries: number | null; badge_requests: number | null };
	live: { online: number; seeking: number; active_rooms: number; is_open: boolean; maintenance: boolean };
	totals: { students: number; active_today: number; restricted: number };
	days: { d: string; signups: number; rooms: number; letters: number; reports: number | null }[];
	system: {
		mod_pending: number;
		mod_errors_24h: number;
		mod_checked_today: number;
		ai_chats_today: number;
		push_sent_24h: number;
		push_failed_24h: number;
		push_devices: number;
	} | null;
};

export const REASON_LABEL: Record<string, string> = {
	personal_info: '신상 캐묻기',
	sexual: '성적 발언',
	harassment: '욕설·괴롭힘',
	hate: '혐오 표현',
	impersonation: '사칭',
	catfish: '넷카마 신고',
	spam: '도배·광고',
	other: '기타',
	/** AI 자동 감지만 붙인다 (학생 신고 사유에는 없음) */
	self_harm: '위기 신호(자해·자살)'
};

export const STATUS_LABEL: Record<ReportStatus, string> = {
	open: '미처리',
	reviewing: '검토 중',
	actioned: '조치 완료',
	dismissed: '기각'
};

/** 신고 목록 탭 (채팅·편지 공용) — ?status= 값 */
export const REPORT_TABS = [
	...(Object.entries(STATUS_LABEL) as [ReportStatus, string][]).map(([v, label]) => ({ v, label })),
	{ v: 'all', label: '전체' }
] as const;

// ── 익명편지 신고 (private.letter_reports) ─────────────────────────────
/** 신고 대상 — 이름 편지(Phase 23, letter_id = 편지 줄기 id). letter · comment 는 걷어낸 옛 공개 편지 (Phase 85) */
export const TARGET_LABEL: Record<string, string> = { letter: '편지', comment: '댓글', dm: '이름 편지', tree: '트리 편지' };

export type LetterReportRow = ReportBase & {
	target_type: 'letter' | 'comment' | 'dm' | 'tree';
	letter_id: number;
	comment_id: number | null;
	/** 신고한 글 앞부분 (증거 사본에서) */
	preview: string | null;
};

export type LetterReportDetail = {
	report: LetterReportRow & Handled;
	evidence: {
		ord: number;
		kind: 'letter' | 'parent' | 'comment' | 'dm_sender' | 'dm_recipient' | 'tree';
		alias: string | null;
		body: string;
		sent_at: string;
	}[];
	/** 지금 그 편지 줄기가 아직 떠 있는지 · 트리 편지(Phase 120)면 내려졌는지 */
	target: { thread_status?: 'open' | 'closed' | 'removed' | null; note_removed?: boolean | null };
	reported: { status: string; strikes: number; suspended_until: string | null; created_at: string } | null;
	history: ReportHistory[];
	/** 같은 사람이 채팅에서 받은 신고 수 (교차 확인용) */
	chat_reports: number;
	reporter_filed: number;
	reporter_dismissed: number;
};

// ── Phase 11 — 사용자 관리 · 관리자 열람 ────────────────────────────────
export type { StaffRole } from './adminRoles';
import type { StaffRole } from './adminRoles';

export type UserRow = {
	id: string;
	nickname: string | null;
	status: AccountStatus;
	suspended_until: string | null;
	strikes: number;
	verified: boolean;
	onboarded: boolean;
	created_at: string;
	online: boolean;
	last_seen: string | null;
	staff_role: StaffRole | null;
	reports_received: number;
};

/** 실시간 현황 한 줄 — rooms(살아 있는 방 id)는 관리자에게만, 운영진은 null */
export type LiveUser = {
	id: string;
	nickname: string | null;
	status: AccountStatus;
	suspended_until: string | null;
	onboarded: boolean;
	staff_role: StaffRole | null;
	online: boolean;
	last_seen: string | null;
	seeking: boolean;
	room_count: number;
	/** 둘 다 대화 화면을 보고 있는 방 수 (Phase 35) — 이것만 "대화 중" */
	talking?: number;
	rooms: string[] | null;
};

export type UserDetail = {
	profile: {
		id: string;
		nickname: string | null;
		bio: string;
		interests: string[];
		mbti: string | null;
		gender: 'm' | 'f' | 'x';
		want: 'm' | 'f' | 'any';
		status: AccountStatus;
		suspended_until: string | null;
		strikes: number;
		verified: boolean;
		onboarded: boolean;
		created_at: string;
	};
	online: boolean;
	last_seen: string | null;
	staff_role: StaffRole | null;
	counts: { rooms: number; open_rooms: number; letters: number; reports_filed: number; reports_dismissed: number };
	chat_reports: ReportHistory[];
	letter_reports: (ReportHistory & { target_type: LetterReportRow['target_type'] })[];
	history: { action: string; staff_id: string | null; detail: Record<string, unknown>; created_at: string }[];
};

export type UserRoomRow = {
	id: string;
	status: RoomStatus;
	created_at: string;
	closed_at: string | null;
	close_reason: string | null;
	live: boolean;
	alias: string;
	partner_id: string | null;
	partner_nickname: string | null;
	message_count: number;
};

export type RoomRow = {
	id: string;
	status: RoomStatus;
	created_at: string;
	closed_at: string | null;
	close_reason: string | null;
	round: number;
	live: boolean;
	members: { seat: 1 | 2; user_id: string; nickname: string | null }[] | null;
	message_count: number;
};

export type RoomView = {
	room: {
		id: string;
		status: string;
		round: number;
		created_at: string;
		armed_at: string | null;
		expires_at: string;
		closed_at: string | null;
		close_reason: string | null;
		live: boolean;
	};
	members: { seat: 1 | 2; user_id: string; open: boolean; alias: string; nickname: string | null; status: string }[];
	messages: {
		id: number;
		seat: 0 | 1 | 2;
		body: string;
		created_at: string;
		/** 답장 대상 메시지 id (Phase 18) */
		reply_to?: number | null;
		/** 자리별 공감 { "1": "heart" } — 없으면 null */
		reactions: Partial<Record<'1' | '2', ReactionKey>> | null;
	}[];
};

export const CLOSE_LABEL: Record<string, string> = {
	expired: '시간 만료',
	declined: '연장 거절',
	skipped: '넘김',
	no_show: '미입장',
	left: '나감',
	reported: '신고',
	blocked: '차단',
	admin: '운영 조치'
};

/**
 * 표에 쓰는 시각 — "9/23 14:05". 짧고 폭이 일정해서 칸 안에서 줄바꿈되지 않는다.
 * 운영자 화면은 서버(Cloudflare, UTC)에서 그리므로 시간대를 한국으로 못박는다 — 안 그러면 9시간 어긋난다.
 */
const KST = new Intl.DateTimeFormat('en-US', {
	timeZone: 'Asia/Seoul',
	month: 'numeric',
	day: 'numeric',
	hour: '2-digit',
	minute: '2-digit',
	hourCycle: 'h23'
});
export function fmtTime(s: string) {
	const p = Object.fromEntries(KST.formatToParts(new Date(s)).map((x) => [x.type, x.value]));
	return `${p.month}/${p.day} ${p.hour}:${p.minute}`;
}

/** 메시지 시각 — "14:05:09" (한국 시간) */
export const fmtClock = (s: string | number) =>
	new Date(s).toLocaleTimeString('ko-KR', { timeZone: 'Asia/Seoul', hour: '2-digit', minute: '2-digit', second: '2-digit' });

/** 사용자 id 앞 6자리 — 같은 사람인지 알아보는 용도. 신원이 아니다. */
export const shortId = (id: string | null | undefined) => (id ? id.slice(0, 6) : '—');

/** 활동 기록(audit_log.action) 표시 이름 */
export const ACTION_LABEL: Record<string, string> = {
	account_delete_started: '계정 삭제 시작',
	account_delete_failed: '계정 삭제 실패',
	account_delete_complete: '계정 삭제 완료',
	view_identity: '신원 열람',
	search_email: '이메일 검색',
	view_room: '대화 열람',
	view_letter_authors: '편지 작성자 확인',
	view_user_letters: '편지 활동 열람',
	auto_suspend: '자동 정지 (채팅)',
	auto_suspend_letters: '자동 정지 (편지)',
	sanction_warn: '경고',
	sanction_suspend: '기간 정지',
	sanction_ban: '영구 정지',
	sanction_reinstate: '정지 풀기',
	report_open: '신고 다시 열기',
	report_reviewing: '검토 시작',
	report_actioned: '조치 완료',
	report_dismissed: '신고 기각',
	letter_report_open: '편지 신고 다시 열기',
	letter_report_reviewing: '편지 신고 검토',
	letter_report_actioned: '편지 신고 조치',
	letter_report_dismissed: '편지 신고 기각',
	remove_letter: '편지 내림',
	remove_comment: '댓글 내림',
	update_settings: '설정 변경',
	update_banned_terms: '금칙어 변경',
	export_messages: '대화 백업 (CSV)',
	roster_import: '명렬표 반영',
	post_notice: '공지 올림',
	remove_notice: '공지 내림',
	release: '업데이트 반영',
	remove_dm: '이름 편지 내림',
	personal_notice: '개인 공지 보냄',
	remove_personal_notice: '개인 공지 거둠',
	answer_inquiry: '문의 답변',
	grant_badge: '특별 업적 줌',
	grant_nickname_tickets: '닉네임 변경권 줌',
	grant_cookies: '쿠키 주기 · 빼기',
	grant_title: '칭호 주기',
	remove_tree_note: '트리 편지 내리기',
	restore_tree_note: '트리 편지 다시 보이기',
	revoke_badge: '특별 업적 거둠',
	// Phase 50 · 51 — 운영진 관리
	set_staff: '운영진 지정 · 변경',
	set_role_perms: '역할 권한 변경',
	set_owner: '최고 관리자 지정'
};

/** 한 학생의 특별 업적 (admin_user_badges, Phase 44) — 운영진이 주고 거두는 것만 */
export type UserBadgeRow = { code: string; title: string; description: string; has: boolean; earned_at: string | null };
/** 쿠키 (Phase 109) — 잔액 + 최근 20줄 (최신이 먼저). reason: staff · mission · attend · shop … */
export type UserCookies = { balance: number; recent: { delta: number; reason: string; at: string }[] };

/** 운영자 뱃지 화면 (Phase 71) — 줄 수 있는 뱃지 · 가진 사람 수 (admin_badges) */
export type BadgeAdminRow = { code: string; title: string; description: string; icon: string; category: string; holders: number };
/** 한 뱃지를 가진 학생 (admin_badge_holders) */
export type BadgeHolderRow = { id: string; nickname: string | null; status: AccountStatus; earned_at: string };
/** 학생이 보낸 뱃지 요청 (admin_badge_requests, Phase 84) — 학번 · 이름 · 사진이 있어 관리자만 */
export type BadgeRequestRow = {
	id: number;
	user_id: string;
	kind: 'proof' | 'club' | 'new';
	code: string | null;
	/** 앱에 없는 뱃지 · 동아리 이름 */
	title: string | null;
	/** 앱에 있는 뱃지 이름 */
	badge: string | null;
	note: string;
	member_nos: number[];
	/** Storage badge-proofs 경로 (결정하면 비어 있다) */
	photos: string[];
	status: 'pending' | 'approved' | 'rejected';
	staff_note: string | null;
	created_at: string;
	decided_at: string | null;
	name: string | null;
	grade: number | null;
	no: string | null;
	/** 이미 그 뱃지를 가졌나 */
	has: boolean;
};

/** 학생 문의 (admin_inquiries, Phase 37) — 답변하면 그 학생에게 개인 공지로 간다 */
export type InquiryRow = {
	id: number;
	user_id: string;
	kind: 'use' | 'safety' | 'account' | 'bug' | 'etc';
	body: string;
	created_at: string;
	answer: string | null;
	answered_at: string | null;
};

/** 한 사람에게 보낸 개인 공지 (admin_personal_notices, Phase 35) */
export type PersonalNoticeRow = { id: number; kind: 'message' | 'warning'; title: string; body: string; created_at: string; read_at: string | null };

/** 공지사항 (admin_notices) */
export type NoticeRow = { id: number; title: string; body: string; created_at: string; release?: boolean };
