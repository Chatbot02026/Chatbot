-- «Təhlükə» sayğacı: 1 dəqiqə 30 saniyə.
-- Supabase SQL Editor-də BİR DƏFƏ işə salın.
create or replace function public.threat_archive_expiry()
returns trigger language plpgsql set search_path = public as $$
begin
  new.expires_at := now() + interval '90 seconds';
  return new;
end $$;

drop trigger if exists threat_archive_expiry on public.threat_archives;
create trigger threat_archive_expiry
  before insert on public.threat_archives
  for each row execute function public.threat_archive_expiry();
