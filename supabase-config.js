// Supabase Dashboard → Project Settings → API dəyərləri.
// Yalnız public anon/publishable açarı yazın. service_role açarını heç vaxt bura qoymayın.
// index.html və admin.html bu faylı import edir, ona görə dəyərləri yalnız burada dəyişmək kifayətdir.
export const SUPABASE_URL = 'https://osivyhfeoqkjhkdwbpuv.supabase.co';
export const SUPABASE_ANON_KEY = 'sb_publishable_ulAwP2lNqi8TvXCx4vXjNA_ZIJqcmyG';

// Web Push üçün PUBLIC açar (gizli deyil). Gizli açar yalnız Supabase Edge Function secret-ində saxlanır.
export const VAPID_PUBLIC_KEY = 'BGfkBA9-_eaZYoo11QIEI7PYx0ZHc-V2iIFNev_mj_5BtWywwxcSkN24lFeTQCQrzSz3S0XVXGvPnoAXwcu4hwE';
