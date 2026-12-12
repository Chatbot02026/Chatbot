-- Admin qrup kodunu dəyişə və «Təhlükə» işarəsini götürə bilsin
-- («permission denied for table groups» düzəlişi). Supabase SQL Editor-də BİR DƏFƏ işə salın.
create or replace function public.admin_set_code(p_group uuid, p_code text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not coalesce(public.is_admin(), false) then raise exception 'not_admin'; end if;
  if coalesce(length(p_code), 0) not between 1 and 72 then raise exception 'bad_code'; end if;
  update public.groups set invite_code = upper(p_code) where id = p_group;
end $$;

create or replace function public.admin_clear_threat(p_group uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not coalesce(public.is_admin(), false) then raise exception 'not_admin'; end if;
  update public.groups set threat = false where id = p_group;
end $$;

revoke all on function public.admin_set_code(uuid, text) from public, anon;
revoke all on function public.admin_clear_threat(uuid) from public, anon;
grant execute on function public.admin_set_code(uuid, text) to authenticated;
grant execute on function public.admin_clear_threat(uuid) to authenticated;
