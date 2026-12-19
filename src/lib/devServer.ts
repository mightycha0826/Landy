import { env } from '$env/dynamic/public';

/**
 * 개발자 서버인가 (Phase 118) — Worker cnsatinder-dev 만 PUBLIC_DEV_SERVER = "1" (wrangler.jsonc 의 env.dev).
 * 본 서버와 DB 는 같다. 여기서는 관리자 · 개발자(my_account 의 dev_access)만 쓰고, 그 사람들에게는 서버 점검 화면을 띄우지 않는다
 * (DB 도 private.in_maintenance 에서 같은 사람을 막지 않는다).
 */
export const DEV_SERVER = env.PUBLIC_DEV_SERVER === '1';
