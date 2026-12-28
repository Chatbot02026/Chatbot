// Edge Function «push»: yeni mesaj gələndə qrupun digər üzvlərinə Web Push göndərir (mətn göndərilmir).
// Açarlar və çağırış sirri public.push_config cədvəlindədir (yalnız service_role oxuya bilir).
// VAPID cütü ilk çağırışda serverdə yaranır. «Verify JWT» söndürülüb: x-push-secret yoxlanılır.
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

const SB = Deno.env.get("SUPABASE_URL")!;
const KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const rest = (path: string, init: RequestInit = {}) =>
  fetch(`${SB}/rest/v1/${path}`, { ...init, headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, "Content-Type": "application/json", ...(init.headers || {}) } });

type Config = { push_secret: string; vapid_public: string | null; vapid_private: string | null };
async function loadConfig(): Promise<Config> {
  const r = await rest("push_config?select=push_secret,vapid_public,vapid_private&id=eq.1");
  if (!r.ok) throw new Error("config " + r.status);
  const [c] = await r.json();
  if (c.vapid_public && c.vapid_private) return c;
  const kp = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]) as CryptoKeyPair;
  const pub = toB64u(await crypto.subtle.exportKey("raw", kp.publicKey));
  const d = (await crypto.subtle.exportKey("jwk", kp.privateKey)).d!;
  await rest("push_config?id=eq.1&vapid_public=is.null", { method: "PATCH", body: JSON.stringify({ vapid_public: pub, vapid_private: d }) });
  return await loadConfig();
}

async function vapidJwt(c: Config, aud: string) {
  const pub = fromB64u(c.vapid_public!);
  const key = await crypto.subtle.importKey("jwk",
    { kty: "EC", crv: "P-256", x: toB64u(pub.slice(1, 33)), y: toB64u(pub.slice(33, 65)), d: c.vapid_private!, ext: true },
    { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const exp = Math.floor(Date.now() / 1000) + 12 * 3600;
  const head = toB64u(enc.encode(JSON.stringify({ typ: "JWT", alg: "ES256" })));
  const body = toB64u(enc.encode(JSON.stringify({ aud, exp, sub: "https://dzcjmaobvtctmzgwzncn.supabase.co" })));
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, enc.encode(`${head}.${body}`));
  return `${head}.${body}.${toB64u(sig)}`;
}

async function sendPush(c: Config, endpoint: string) {
  return await fetch(endpoint, {
    method: "POST",
    headers: {
      Authorization: `vapid t=${await vapidJwt(c, new URL(endpoint).origin)}, k=${c.vapid_public}`,
      TTL: "86400", Urgency: "high", "Content-Length": "0",
    },
  });
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

Deno.serve(async (req) => {
  const c = await loadConfig();
  if (req.headers.get("x-push-secret") !== c.push_secret) return new Response("forbidden", { status: 403 });
  let p: { group_id?: string; user_id?: string } = {};
  try { p = await req.json(); } catch (_) { /* boş */ }
  const me = p.user_id ?? "00000000-0000-0000-0000-000000000000";
  if (!p.group_id || !UUID.test(p.group_id) || !UUID.test(me)) return new Response("bad request", { status: 400 });

  const mr = await rest(`group_members?select=user_id&group_id=eq.${p.group_id}&user_id=neq.${me}`);
  const mem: { user_id: string }[] = mr.ok ? await mr.json() : [];
  if (!mem.length) return new Response(JSON.stringify({ sent: 0 }));
  const sr = await rest(`push_subscriptions?select=endpoint&user_id=in.(${mem.map((m) => m.user_id).join(",")})`);
  const subs: { endpoint: string }[] = sr.ok ? await sr.json() : [];

  let sent = 0, gone = 0;
  await Promise.allSettled(subs.map(async (s) => {
    try {
      const r = await sendPush(c, s.endpoint);
      if (r.status === 404 || r.status === 410) {
        gone++;
        await rest(`push_subscriptions?endpoint=eq.${encodeURIComponent(s.endpoint)}`, { method: "DELETE" });
      } else if (r.ok) sent++;
      else console.warn("push", r.status, await r.text().catch(() => ""));
    } catch (e) { console.warn("push error", String(e)); }
  }));
  return new Response(JSON.stringify({ sent, gone }), { headers: { "Content-Type": "application/json" } });
});
