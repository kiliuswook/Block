// 우편 도착 푸시 (2026-12-15, docs/systems/push.md) — 2026-12-16 운영 cattris 에 배포(대시보드 편집기, Verify JWT 끔).
// 우편 insert 트리거(server/supabase/ops/push.sql → pg_net)가 부른다. 사람(앱)은 부르지 않는다.
// 받는 것: { users: uuid[], broadcast: boolean, kind: "mail" | "notice" | "reward" }
// 하는 일: push_tokens 에서 켜진 토큰을 읽어 FCM HTTP v1 로 보낸다. 죽은 토큰(UNREGISTERED)은 끈다(지우지 않는다).
//
// 시크릿 (Supabase 대시보드 > Edge Functions > Secrets — 저장소에 넣지 않는다):
//   FCM_SERVICE_ACCOUNT  Firebase 서비스 계정 JSON 전체 (firebase.messaging 권한)
//   PUSH_HOOK_SECRET     Vault 'push_hook_secret' 과 같은 값 (트리거만 부를 수 있게)
//   SUPABASE_URL · SUPABASE_SERVICE_ROLE_KEY 는 Supabase 가 넣어 준다.
// 배포: supabase functions deploy push-mail --no-verify-jwt --project-ref <ref>
//   (--no-verify-jwt: 트리거가 JWT 없이 부른다. 대신 x-push-secret 을 확인한다)
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// 알림 문구 — 앱 번역 키 PUSH_MAIL_TITLE / PUSH_MAIL_BODY 와 같은 글. 없는 언어는 영어.
const TEXT: Record<string, Record<string, [string, string]>> = {
	mail: {
		ko: ["우편이 도착했다냥!", "우편함에 보상이 기다린다냥. 잊지 말고 받아 가라냥!"],
		en: ["You've got mail!", "A reward is waiting in your mailbox."],
		ja: ["郵便が届いたにゃ！", "郵便箱でごほうびが待ってるにゃ！"],
		zh_CN: ["收到邮件了喵！", "邮箱里有奖励在等你喵！"],
		zh_TW: ["收到郵件了喵！", "郵箱裡有獎勵在等你喵！"],
	},
	reward: {
		ko: ["주간 랭킹 보상이 왔다냥!", "우편함에서 랭킹 보상을 받아 가라냥!"],
		en: ["Weekly ranking reward!", "Your ranking reward is in your mailbox."],
		ja: ["週間ランキング報酬にゃ！", "郵便箱でランキング報酬を受け取ってにゃ！"],
		zh_CN: ["周排行奖励到了喵！", "去邮箱领取排行奖励吧喵！"],
		zh_TW: ["週排行獎勵到了喵！", "去郵箱領取排行獎勵吧喵！"],
	},
	notice: {
		ko: ["우편이 도착했다냥!", "새 소식이 우편함에 있다냥."],
		en: ["You've got mail!", "There's news in your mailbox."],
		ja: ["郵便が届いたにゃ！", "郵便箱にお知らせがあるにゃ。"],
		zh_CN: ["收到邮件了喵！", "邮箱里有新消息喵。"],
		zh_TW: ["收到郵件了喵！", "郵箱裡有新消息喵。"],
	},
};

const CONCURRENCY = 20;

function pick(kind: string, lang: string): [string, string] {
	const t = TEXT[kind] ?? TEXT.mail;
	return t[lang] ?? t[lang.split("_")[0]] ?? t.en;
}

// --- 구글 OAuth (서비스 계정 JWT → access token, 1시간 캐시) ---------------------------------
let cached: { token: string; exp: number } | null = null;

function b64url(data: ArrayBuffer | string): string {
	const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
	let s = "";
	for (const b of bytes) s += String.fromCharCode(b);
	return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function accessToken(sa: { client_email: string; private_key: string }): Promise<string> {
	const now = Math.floor(Date.now() / 1000);
	if (cached && cached.exp - 60 > now) return cached.token;
	const head = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
	const claim = b64url(JSON.stringify({
		iss: sa.client_email,
		scope: "https://www.googleapis.com/auth/firebase.messaging",
		aud: "https://oauth2.googleapis.com/token",
		iat: now,
		exp: now + 3600,
	}));
	const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
	const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
	const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
		false, ["sign"]);
	const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${head}.${claim}`));
	const r = await fetch("https://oauth2.googleapis.com/token", {
		method: "POST",
		headers: { "Content-Type": "application/x-www-form-urlencoded" },
		body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${head}.${claim}.${b64url(sig)}`,
	});
	const j = await r.json();
	if (!j.access_token) throw new Error("oauth failed");
	cached = { token: j.access_token, exp: now + Number(j.expires_in ?? 3600) };
	return cached.token;
}

// --- 보내기 ---------------------------------------------------------------------------------
type Row = { token: string; platform: string; lang: string };

async function send(project: string, bearer: string, row: Row, kind: string): Promise<"ok" | "dead" | "fail"> {
	const [title, body] = pick(kind, row.lang);
	const msg = {
		message: {
			token: row.token,
			notification: { title, body },
			data: { kind },
			// 같은 종류는 하나로 합친다 (여러 통이 와도 알림은 한 줄)
			// icon = 앱 안 흰 실루엣 그림(assets/NotificationSchedulerPlugin, 행동력 알림과 같은 것) — 없으면 컬러 앱 아이콘이 흰 원으로 나온다
			android: { collapse_key: "mail", notification: { tag: "mail", channel_id: "cattris_main", icon: "ic_default_notification" } },
			apns: { headers: { "apns-collapse-id": "mail" }, payload: { aps: { sound: "default" } } },
		},
	};
	const r = await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`, {
		method: "POST",
		headers: { Authorization: `Bearer ${bearer}`, "Content-Type": "application/json" },
		body: JSON.stringify(msg),
	});
	if (r.ok) return "ok";
	const t = await r.text();
	if (r.status === 404 || t.includes("UNREGISTERED")) return "dead";
	return "fail";
}

Deno.serve(async (req) => {
	if (req.method !== "POST") return new Response("method", { status: 405 });
	const secret = Deno.env.get("PUSH_HOOK_SECRET");
	if (!secret || req.headers.get("x-push-secret") !== secret) return new Response("forbidden", { status: 403 });
	const saRaw = Deno.env.get("FCM_SERVICE_ACCOUNT");
	if (!saRaw) return new Response("fcm not configured", { status: 503 });
	const sa = JSON.parse(saRaw);

	const { users = [], broadcast = false, kind = "mail" } = await req.json().catch(() => ({}));
	const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

	// 켜진 토큰 읽기 (전체 우편은 1000개씩 끝까지)
	const rows: Row[] = [];
	for (let from = 0; ; from += 1000) {
		let q = db.from("push_tokens").select("token, platform, lang").eq("enabled", true);
		if (!broadcast) q = q.in("user_id", (users as string[]).slice(0, 1000));
		const { data, error } = await q.range(from, from + 999);
		if (error) return new Response(error.message, { status: 500 });
		rows.push(...(data as Row[]));
		if (!broadcast || (data?.length ?? 0) < 1000) break;
	}
	if (rows.length === 0) return Response.json({ sent: 0 });

	const bearer = await accessToken(sa);
	const dead: string[] = [];
	let sent = 0, failed = 0;
	for (let i = 0; i < rows.length; i += CONCURRENCY) {
		const part = rows.slice(i, i + CONCURRENCY);
		const res = await Promise.all(part.map((r) => send(sa.project_id, bearer, r, kind)));
		res.forEach((v, k) => {
			if (v === "ok") sent++;
			else if (v === "dead") dead.push(part[k].token);
			else failed++;
		});
	}
	if (dead.length > 0) {
		await db.from("push_tokens").update({ enabled: false }).in("token", dead);
	}
	return Response.json({ sent, dead: dead.length, failed });
});
