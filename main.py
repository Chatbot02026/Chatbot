import time
from collections import defaultdict, deque
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse, JSONResponse


# FastAPI-nin daxili OpenTelemetry-si Vercel-in vendor etdiyi kitabxana ilə uyğun gəlmir
# («get_logger() takes 1 positional argument» → hər sorğu 500). Bizə lazım deyil, söndürülüb.
# Köhnə FastAPI versiyaları bu açarı sadəcə nəzərə almır.
app = FastAPI(
    title="Chatbot",
    version="1.2.1",
    telemetry={"tracing": False, "metrics": False, "logs": False, "operation_spans": False, "auto_configure": False},
)
ROOT = Path(__file__).resolve().parent

HTML = "text/html; charset=utf-8"
JS = "text/javascript; charset=utf-8"
MANIFEST = "application/manifest+json; charset=utf-8"
PNG = "image/png"
WEBP = "image/webp"

# Yalnız bu fayllar açıq verilir (main.py, schema.sql və s. kənardan oxuna bilməz).
STATIC_FILES: dict[str, tuple[str, str]] = {
    "index.html": (HTML, "no-store"),
    "admin.html": (HTML, "no-store"),
    "supabase-config.js": (JS, "no-cache"),
    "e2e.js": (JS, "no-cache"),
    "sw.js": (JS, "no-cache"),
    "chatfx.js": (JS, "no-cache"),
    "manifest.json": (MANIFEST, "no-cache"),
    "admin-manifest.json": (MANIFEST, "no-cache"),
    "icon-192.png": (PNG, "public, max-age=86400"),
    "icon-512.png": (PNG, "public, max-age=86400"),
    "icon-maskable-512.png": (PNG, "public, max-age=86400"),
}

# Supabase layihəsinin ünvanı (supabase-config.js ilə eyni). Dəyişəndə burada da yenilə.
SUPABASE_HOST = "osivyhfeoqkjhkdwbpuv.supabase.co"

# XSS və məlumat sızması əleyhinə: yalnız lazım olan mənbələrə icazə verilir.
# 'unsafe-inline' səhifələrdəki daxili <script>/<style> üçün qalır, qalan hər şey məhdudlaşdırılıb.
CSP = "; ".join(
    [
        "default-src 'self'",
        "script-src 'self' 'unsafe-inline' https://esm.sh",
        "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
        "font-src 'self' https://fonts.gstatic.com data:",
        "img-src 'self' data: blob:",
        f"connect-src 'self' https://{SUPABASE_HOST} wss://{SUPABASE_HOST} https://esm.sh",
        "worker-src 'self'",
        "manifest-src 'self'",
        "object-src 'none'",
        "base-uri 'none'",
        "form-action 'self'",
        "frame-ancestors 'none'",
    ]
)

SECURITY_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Content-Security-Policy": CSP,
    "Strict-Transport-Security": "max-age=31536000; includeSubDomains",
    "Referrer-Policy": "same-origin",
    "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
    "Cross-Origin-Opener-Policy": "same-origin",
}

# Bot və DDoS əleyhinə sadə sorğu limiti (IP başına sürüşən pəncərə).
# Qeyd: Vercel-də hər instance ayrı yaddaşa malikdir, ona görə bu əsas qoruma qatıdır;
# güclü hücumlar üçün Vercel Firewall / WAF qaydası da əlavə edilməlidir.
RATE_LIMIT = 120          # pəncərədə maksimum sorğu
RATE_WINDOW = 60.0        # saniyə
_hits: dict[str, deque[float]] = defaultdict(deque)


def client_ip(request: Request) -> str:
    fwd = request.headers.get("x-forwarded-for", "")
    if fwd:
        return fwd.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


@app.middleware("http")
async def protect(request: Request, call_next):
    ip = client_ip(request)
    now = time.monotonic()
    q = _hits[ip]
    while q and now - q[0] > RATE_WINDOW:
        q.popleft()
    if len(q) >= RATE_LIMIT:
        retry = max(1, int(RATE_WINDOW - (now - q[0])))
        return JSONResponse(
            {"detail": "Çox sayda sorğu. Bir az sonra yenidən cəhd edin."},
            status_code=429,
            headers={"Retry-After": str(retry), **SECURITY_HEADERS},
        )
    q.append(now)
    if len(_hits) > 5000:  # yaddaşın şişməməsi üçün köhnə qeydləri təmizlə
        for k in [k for k, v in _hits.items() if not v or now - v[-1] > RATE_WINDOW]:
            _hits.pop(k, None)
    response = await call_next(request)
    for k, v in SECURITY_HEADERS.items():
        response.headers.setdefault(k, v)
    return response


def serve(filename: str) -> FileResponse:
    entry = STATIC_FILES.get(filename)
    path = ROOT / filename
    if entry is None or not path.is_file():
        raise HTTPException(status_code=404, detail="Not found")
    media_type, cache_control = entry
    return FileResponse(
        path,
        media_type=media_type,
        headers={"Cache-Control": cache_control, **SECURITY_HEADERS},
    )


@app.get("/api/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "service": "Chatbot"}


@app.get("/", include_in_schema=False)
async def home() -> FileResponse:
    return serve("index.html")


@app.get("/admin", include_in_schema=False)
async def admin_alias() -> FileResponse:
    return serve("admin.html")


@app.get("/{filename}", include_in_schema=False)
async def static_file(filename: str) -> FileResponse:
    return serve(filename)
