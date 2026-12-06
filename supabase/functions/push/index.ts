// Edge Function «push»: yeni mesaj gələndə qrupun digər üzvlərinin cihazlarına Web Push göndərir.
// Mesajın mətni GÖNDƏRİLMİR (uçdan-uca şifrə qorunur): bildiriş yalnız «yeni mesaj var» deyir.
//
// Secrets (Supabase → Edge Functions → Secrets):
//   VAPID_PUBLIC, VAPID_PRIVATE, VAPID_SUBJECT (məs. mailto:siz@example.com), PUSH_SECRET
// SUPABASE_URL və SUPABASE_SERVICE_ROLE_KEY avtomatik verilir.
// «Verify JWT» söndürülməlidir — çağıranı x-push-secret başlığı ilə yoxlayırıq.
import { createClient } from "jsr:@supabase/supabase-js@2";

const enc = new TextEncoder();
const toB64u = (buf: ArrayBuffer | Uint8Array) => {
  const u = buf instanceof Uint8Array ? buf : new Uint8Array(buf);
  let s = ""; for (const b of u) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};
const fromB64u = (s: string) => {
  s = s.replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) s += "=";
  const bin = atob(s); return Uint8Array.from(bin, (c) => c.charCodeAt(0));
};

let signKey: CryptoKey | null = null;
async function getKey() {
  if (signKey) return signKey;
  const pub = fromB64u(Deno.env.get("VAPID_PUBLIC")!);
  signKey = await crypto.subtle.importKey(
    "jwk",
    { kty: "EC", crv: "P-256", x: toB64u(pub.slice(1, 33)), y: toB64u(pub.slice(33, 65)), d: Deno.env.get("VAPID_PRIVATE")!, ext: true },
    { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"],
  );
  return signKey;
}

const jwtCache = new Map<string, { jwt: string; exp: number }>();
async function vapidJwt(aud: string) {
  const now = Math.floor(Date.now() / 1000);
  const hit = jwtCache.get(aud);
  if (hit && hit.exp - now > 600) return hit.jwt;
  const exp = now + 12 * 3600;
  const head = toB64u(enc.encode(JSON.stringify({ typ: "JWT", alg: "ES256" })));
  const body = toB64u(enc.encode(JSON.stringify({ aud, exp, sub: Deno.env.get("VAPID_SUBJECT") || "mailto:admin@example.com" })));
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, await getKey(), enc.encode(`${head}.${body}`));
  const jwt = `${head}.${body}.${toB64u(sig)}`;
  jwtCache.set(aud, { jwt, exp });
  return jwt;
}

// Boş (payload-suz) push: brauzerin service worker-i bildirişi özü göstərir.
async function sendPush(endpoint: string) {
  const aud = new URL(endpoint).origin;
  return await fetch(endpoint, {
    method: "POST",
    headers: {
      Authorization: `vapid t=${await vapidJwt(aud)}, k=${Deno.env.get("VAPID_PUBLIC")}`,
      TTL: "86400",
      Urgency: "high",
      "Content-Length": "0",
    },
  });
}

Deno.serve(async (req) => {
  if (req.headers.get("x-push-secret") !== Deno.env.get("PUSH_SECRET")) return new Response("forbidden", { status: 403 });
  let p: { group_id?: string; user_id?: string } = {};
  try { p = await req.json(); } catch (_) { /* boş */ }
  if (!p.group_id) return new Response("bad request", { status: 400 });

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: mem } = await db.from("group_members").select("user_id").eq("group_id", p.group_id).neq("user_id", p.user_id ?? "00000000-0000-0000-0000-000000000000");
  const ids = (mem ?? []).map((m: { user_id: string }) => m.user_id);
  if (!ids.length) return new Response(JSON.stringify({ sent: 0 }));
  const { data: subs } = await db.from("push_subscriptions").select("endpoint").in("user_id", ids);

  let sent = 0, gone = 0;
  await Promise.allSettled((subs ?? []).map(async (s: { endpoint: string }) => {
    try {
      const r = await sendPush(s.endpoint);
      if (r.status === 404 || r.status === 410) { gone++; await db.from("push_subscriptions").delete().eq("endpoint", s.endpoint); }
      else if (r.ok) sent++;
      else console.warn("push", r.status, await r.text().catch(() => ""));
    } catch (e) { console.warn("push error", String(e)); }
  }));
  return new Response(JSON.stringify({ sent, gone }), { headers: { "Content-Type": "application/json" } });
});
