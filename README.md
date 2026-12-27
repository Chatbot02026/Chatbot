# Chatbot — FastAPI, Supabase və Vercel

## Repo quruluşu

Bu faylları GitHub repository-nin əsas qovluğuna yerləşdir:

- `main.py` — Vercel-in FastAPI giriş nöqtəsi; `/` üçün çat, `/admin.html` üçün admin səhifəsi verir.
- `requirements.txt` — FastAPI və yerli işlətmək üçün Uvicorn asılılıqları.
- `pyproject.toml` — Vercel-ə `main:app` giriş nöqtəsini açıq şəkildə bildirir.
- `vercel.json` — Vercel Framework Preset-i FastAPI edir və HTML fayllarını funksiyaya əlavə edir.
- `index.html`, `admin.html` — müvafiq çat və admin səhifələri.
- `supabase/schema.sql` — Supabase cədvəlləri, giriş qaydaları, RPC funksiyaları və PDF storage.

`main.py` Vercel-in tanıdığı standart giriş faylıdır və içində `app = FastAPI(...)` var. Buna görə `tool.vercel.entrypoint` ayrıca təyin etmək lazım deyil.

## Supabase quraşdırması

1. Supabase-də layihə yarat.
2. `supabase/schema.sql` faylını Supabase **SQL Editor**-də bir dəfə işə sal.
3. Supabase Project Settings → API bölməsindən Project URL və public anon/publishable key-i götür.
4. `index.html` və `admin.html` daxilindəki `SUPABASE_URL` və `SUPABASE_ANON_KEY` nümunə dəyərlərini dəyiş.
5. Supabase Auth URL Configuration-da Vercel saytının domain-ini Site URL və Redirect URLs-a əlavə et.

`service_role` secret açarını heç vaxt HTML/JavaScript-ə yerləşdirmə. Məlumatlara girişi SQL-dəki RLS qaydaları məhdudlaşdırır.

## Vercel-də yayımlamaq

GitHub repository-ni Vercel-ə bağla və Root Directory-ni repository-nin əsas qovluğu (`.`) seç. `Framework Preset` `FastAPI` olmalıdır. Build command və output directory təyin etməyə ehtiyac yoxdur. `main.py`, `requirements.txt`, `pyproject.toml`, `vercel.json`, HTML faylları və `supabase/` qovluğunun hamısının repository-nin əsas qovluğunda olduğunu yoxla, sonra ən son commit-dən yenidən deploy et.

Vercel yoxlaması: `https://SİZİN-DOMEN/api/health` ünvanı `{"status":"ok","service":"Chatbot"}` qaytarmalıdır.

## Lokal işə salmaq

```sh
python -m pip install -r requirements.txt
uvicorn main:app --reload
```

Lokal saytın əsas ünvanı `http://127.0.0.1:8000`, admin panelin ünvanı `http://127.0.0.1:8000/admin.html` olacaq.

## Əhatə dairəsi və qorunma

E-poçt/şifrə ilə qeydiyyat, qrup yaratmaq və qrup kodu ilə qoşulmaq, real vaxtda mesajlaşma, admin tərəfindən kodun dəyişdirilməsi/qrupun silinməsi və şifrələnmiş PDF arxivi Supabase sxemi ilə işləyir. Mesajlar uçdan-uca şifrələnir (`e2e.js`): hər istifadəçinin açar cütü brauzerdə yaranır, gizli açar PIN ilə qorunur, hər qrupun ayrıca AES-256-GCM açarı var. Bazaya yalnız şifrəli mətn yazılır; girişi həmçinin TLS və RLS qaydaları məhdudlaşdırır.

## SQL faylları və bildirişlər

- Tam sxem: `supabase/schema.sql`. Qovluqdakı digər `.sql` faylları köhnə addımlardır. Onları yenidən işə salmayın, yeni icazə qaydalarını geri qaytara bilər.
- Web Push: `push` Edge Function-u «Verify JWT» söndürülmüş halda yerləşdirin. VAPID açarları ilk çağırışda yaranıb `push_config` cədvəlinə yazılır; `vapid_public` dəyərini `supabase-config.js`-ə köçürün.
