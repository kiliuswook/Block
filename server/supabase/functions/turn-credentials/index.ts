// 4인 대전 TURN 계정 — Cloudflare Realtime TURN 의 짧은 계정(10분)을 만들어 돌려준다.
// 로그인한 사람(익명 계정 포함)만. 판 연결 직전에 앱(mobile/battle/battle_server.gd ice_servers)이 부른다.
// 키는 Supabase 시크릿 CF_TURN_KEY_ID · CF_TURN_KEY_API_TOKEN 에만 둔다 (코드·저장소에 넣지 않는다).
// docs/systems/battle.md 8.3절. 배포: supabase functions deploy turn-credentials --project-ref <ref>
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const TTL = 600; // 초 — 판 4분 + 연결·결과 여유

const cors = {
	"Access-Control-Allow-Origin": "*",
	"Access-Control-Allow-Headers": "authorization, apikey, content-type",
	"Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200): Response {
	return new Response(JSON.stringify(body), {
		status,
		headers: { ...cors, "Content-Type": "application/json" },
	});
}

Deno.serve(async (req) => {
	if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
	if (req.method !== "POST") return json({ error: "method" }, 405);

	// 사용자 토큰 확인 — anon 키만으로는 안 된다 (getUser 가 실제 계정을 돌려줘야 한다)
	const auth = req.headers.get("Authorization") ?? "";
	const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
		global: { headers: { Authorization: auth } },
	});
	const { data, error } = await sb.auth.getUser();
	if (error || !data?.user) return json({ error: "not signed in" }, 401);

	const keyId = Deno.env.get("CF_TURN_KEY_ID");
	const token = Deno.env.get("CF_TURN_KEY_API_TOKEN");
	if (!keyId || !token) return json({ error: "turn not configured" }, 503);

	const r = await fetch(
		`https://rtc.live.cloudflare.com/v1/turn/keys/${keyId}/credentials/generate-ice-servers`,
		{
			method: "POST",
			headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
			body: JSON.stringify({ ttl: TTL }),
		},
	);
	if (!r.ok) return json({ error: "turn upstream " + r.status }, 502);
	const body = await r.json();
	// 응답은 {"iceServers": [...]} (예전 모양은 {"iceServers": {...}}) — 늘 배열로 돌려준다
	let ice = body?.iceServers ?? [];
	if (!Array.isArray(ice)) ice = [ice];
	return json({ iceServers: ice, ttl: TTL });
});
