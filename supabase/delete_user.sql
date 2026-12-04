-- Admin: qrupa qoşulmamış (və ya heç vaxt yazmamış) hesabı tamamilə silmək üçün.
-- Supabase SQL Editor-də BİR DƏFƏ işə salın (təkrar işlətmək zərər vermir).
--
-- Qaydalar:
--   • Yalnız admin çağıra bilər, özünü silə bilməz.
--   • Hazırda qrup üzvü olan və ya qrupda mesajı olan hesab SİLİNMİR
--     (əvvəlcə qrupdan çıxarın) — yazışma tarixçəsi qorunur.
--   • Hesab auth.users-dən və ona bağlı sətirlərdən (təsdiq, sorğular, profil, açarlar) silinir.
--     Şəxs sonra eyni e-poçtla yenidən qeydiyyatdan keçə bilər.

create or replace function public.admin_delete_user(p_user uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  t text;
begin
  if not public.is_admin() then
    raise exception 'Yalnız admin';
  end if;
  if p_user = auth.uid() then
    raise exception 'Öz hesabınızı silmək olmaz';
  end if;
  if exists (select 1 from public.group_members where user_id = p_user) then
    raise exception 'Bu hesab hazırda qrupdadır. Əvvəlcə qrupdan çıxarın.';
  end if;
  if exists (select 1 from public.messages where user_id = p_user) then
    raise exception 'Bu hesabın qrupda mesajları var, silmək olmaz.';
  end if;

  -- user_id sütunu olan, hesaba bağlı cədvəllər (olmayanlar sakitcə keçilir)
  foreach t in array array['user_profiles','join_requests','account_approvals',
                           'removed_members','group_keys','user_keys']
  loop
    if exists (select 1 from information_schema.columns
                where table_schema = 'public' and table_name = t and column_name = 'user_id') then
      execute format('delete from public.%I where user_id = $1', t) using p_user;
    end if;
  end loop;

  delete from auth.users where id = p_user;
end;
$$;

revoke all on function public.admin_delete_user(uuid) from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;
