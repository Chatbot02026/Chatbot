-- Qrup üzvlərinin sayını göstərmək üçün (index.html-də "· N üzv").
-- Supabase SQL Editor-də BİR DƏFƏ işə salın. Yalnız qrup üzvü və ya admin sayı görə bilər.

create or replace function public.group_member_count(p_group uuid)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select case
    when public.is_admin()
      or exists (select 1 from public.group_members
                  where group_id = p_group and user_id = auth.uid())
    then (select count(*)::int from public.group_members where group_id = p_group)
  end;
$$;

revoke all on function public.group_member_count(uuid) from public, anon;
grant execute on function public.group_member_count(uuid) to authenticated;
