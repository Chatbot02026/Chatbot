-- «Məlumatlarım» (istifadəçi) və «İştirakçıların məlumatları» (admin) bölmələri üçün.
-- Supabase SQL Editor-də BİR DƏFƏ işə salın (təkrar işlətmək zərər vermir).
--
-- Kim nəyi görür:
--   • İstifadəçi yalnız öz sətrini oxuyur, yazır və silir.
--   • Admin bütün sətirləri oxuyur (ad, soyad, telefon, əlavə məlumat).
--   • Qrup üzvləri bir-birinin yalnız ADINI (ad + soyad) görür, telefonu yox —
--     bunu aşağıdakı group_member_names funksiyası təmin edir.

-- DİQQƏT: bazada «profiles» adlı başqa cədvəl artıq var, ona toxunulmur.
-- Bu fayl yeni «user_profiles» cədvəlini yaradır.
-- Aşağıdakı sətirlər əvvəlki uğursuz cəhdin köhnə «profiles» cədvəlində qoya biləcəyi qaydaları təmizləyir
-- (heç nə qoymayıbsa, zərəri yoxdur).
drop policy if exists profiles_own_select   on public.profiles;
drop policy if exists profiles_own_insert   on public.profiles;
drop policy if exists profiles_own_update   on public.profiles;
drop policy if exists profiles_own_delete   on public.profiles;
drop policy if exists profiles_admin_select on public.profiles;
drop policy if exists profiles_admin_delete on public.profiles;

create table if not exists public.user_profiles (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  first_name text not null,
  last_name  text not null,
  phone      text not null,
  extra      text,
  updated_at timestamptz not null default now(),
  constraint user_profiles_first_len check (char_length(btrim(first_name)) between 1 and 60),
  constraint user_profiles_last_len  check (char_length(btrim(last_name))  between 1 and 60),
  constraint user_profiles_phone_len check (char_length(btrim(phone))      between 7 and 25),
  constraint user_profiles_extra_len check (extra is null or char_length(extra) <= 500)
);

alter table public.user_profiles enable row level security;

drop policy if exists user_profiles_own_select on public.user_profiles;
create policy user_profiles_own_select on public.user_profiles
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists user_profiles_own_insert on public.user_profiles;
create policy user_profiles_own_insert on public.user_profiles
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists user_profiles_own_update on public.user_profiles;
create policy user_profiles_own_update on public.user_profiles
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- «Təhlükədəyəm» zamanı istifadəçi öz məlumatını silə bilsin
drop policy if exists user_profiles_own_delete on public.user_profiles;
create policy user_profiles_own_delete on public.user_profiles
  for delete to authenticated
  using (user_id = auth.uid());

drop policy if exists user_profiles_admin_select on public.user_profiles;
create policy user_profiles_admin_select on public.user_profiles
  for select to authenticated
  using (public.is_admin());

drop policy if exists user_profiles_admin_delete on public.user_profiles;
create policy user_profiles_admin_delete on public.user_profiles
  for delete to authenticated
  using (public.is_admin());

-- Qrupdakı adları qaytarır (yalnız ad + soyad). Yalnız həmin qrupun üzvü və ya admin çağıra bilər.
-- Qrupda mesaj yazmış, sonra çıxarılmış şəxslərin adı da görünsün deyə mesaj yazanlar da daxildir.
create or replace function public.group_member_names(p_group uuid)
returns table (user_id uuid, full_name text)
language sql
stable
security definer
set search_path = public
as $$
  select p.user_id, btrim(p.first_name) || ' ' || btrim(p.last_name)
    from public.user_profiles p
   where (
           public.is_admin()
        or exists (select 1 from public.group_members me
                    where me.group_id = p_group and me.user_id = auth.uid())
         )
     and (
           exists (select 1 from public.group_members gm
                    where gm.group_id = p_group and gm.user_id = p.user_id)
        or exists (select 1 from public.messages m
                    where m.group_id = p_group and m.user_id = p.user_id)
         );
$$;

revoke all on function public.group_member_names(uuid) from public, anon;
grant execute on function public.group_member_names(uuid) to authenticated;
