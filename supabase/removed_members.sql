-- «Bütün iştirakçılar» bölməsi üçün: qrupdan çıxarılan şəxslərin saxlanılması.
-- Supabase SQL Editor-də BİR DƏFƏ işə salın (təkrar işlətmək zərər vermir).

create table if not exists public.removed_members (
  id         uuid primary key default gen_random_uuid(),
  group_id   uuid,
  group_name text,
  user_id    uuid not null,
  email      text,
  joined_at  timestamptz,
  removed_at timestamptz not null default now()
);

alter table public.removed_members enable row level security;

drop policy if exists removed_members_admin on public.removed_members;
create policy removed_members_admin on public.removed_members
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Üzvü qrupdan çıxarır və «saxlanılanlar»a yazır
create or replace function public.admin_remove_member(p_group uuid, p_user uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_joined timestamptz;
  v_name   text;
  v_email  text;
begin
  if not public.is_admin() then raise exception 'not_admin'; end if;

  select joined_at into v_joined from public.group_members
   where group_id = p_group and user_id = p_user;
  if not found then raise exception 'not_member'; end if;

  select name into v_name from public.groups where id = p_group;

  select coalesce(
    (select email from public.account_approvals where user_id = p_user limit 1),
    (select user_email from public.join_requests
      where user_id = p_user and group_id = p_group
      order by created_at desc limit 1)
  ) into v_email;

  insert into public.removed_members (group_id, group_name, user_id, email, joined_at)
  values (p_group, v_name, p_user, v_email, v_joined);

  delete from public.group_members where group_id = p_group and user_id = p_user;
end;
$$;

-- Saxlanılan şəxsi qrupa geri qaytarır
create or replace function public.admin_restore_member(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare r public.removed_members%rowtype;
begin
  if not public.is_admin() then raise exception 'not_admin'; end if;

  select * into r from public.removed_members where id = p_id;
  if not found then raise exception 'not_found'; end if;
  if r.group_id is null or not exists (select 1 from public.groups where id = r.group_id) then
    raise exception 'group_gone';
  end if;

  insert into public.group_members (group_id, user_id, joined_at)
  select r.group_id, r.user_id, coalesce(r.joined_at, now())
   where not exists (select 1 from public.group_members
                      where group_id = r.group_id and user_id = r.user_id);

  delete from public.removed_members where id = p_id;
end;
$$;

revoke all on function public.admin_remove_member(uuid, uuid) from public, anon;
revoke all on function public.admin_restore_member(uuid)      from public, anon;
grant execute on function public.admin_remove_member(uuid, uuid) to authenticated;
grant execute on function public.admin_restore_member(uuid)      to authenticated;
