-- Mesajı redaktə etmək və silmək üçün. Supabase SQL Editor-də BİR DƏFƏ işə salın (təkrar işlətmək zərər vermir).
--
-- Kim nə edə bilər:
--   • İstifadəçi yalnız ÖZ mesajını redaktə edə və silə bilər.
--   • Admin istənilən mesajı silə bilər.
--   • Redaktədə yalnız mətn (body) və edited_at dəyişə bilər — qrup və müəllif dəyişdirilə bilməz.

alter table public.messages add column if not exists edited_at timestamptz;

drop policy if exists messages_own_update on public.messages;
create policy messages_own_update on public.messages
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists messages_own_delete on public.messages;
create policy messages_own_delete on public.messages
  for delete to authenticated
  using (user_id = auth.uid());

drop policy if exists messages_admin_delete on public.messages;
create policy messages_admin_delete on public.messages
  for delete to authenticated
  using (public.is_admin());

-- yalnız body və edited_at sütunları dəyişdirilə bilsin
revoke update on public.messages from authenticated;
grant  update (body, edited_at) on public.messages to authenticated;
