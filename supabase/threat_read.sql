-- Admin «All PDF»-də arxivi yükləyə bilsin (oxuma icazəsi).
-- Supabase SQL Editor-də BİR DƏFƏ işə salın.
drop policy if exists "admin reads threat archives" on public.threat_archives;
create policy "admin reads threat archives" on public.threat_archives
  for select to authenticated using (public.is_admin());
