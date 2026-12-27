-- Chatbot: Supabase sxeminin canlı bazadan çıxarılmış surəti (2026-12-28).
-- BOŞ layihədə SQL Editor-də bir dəfə işə salın.
-- Əvvəlcə: öz layihə ünvanınızı notify_push() içində dəyişin.
-- admin_cancel_threat funksiyasındakı __CANCEL_WORD_SHA256__ yerinə ləğv sözünüzün SHA-256 hash-ini yazın
-- (həqiqi dəyəri bu açıq repoya yazmayın). Admini əlavə etmək: insert into public.admins(user_id) values ('<uuid>');

create extension if not exists pg_net;
set check_function_bodies = off;

create table if not exists public.account_approvals (
  user_id uuid not null,
  email text,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now(),
  decided_at timestamp with time zone
);
alter table public.account_approvals enable row level security;
create table if not exists public.admin_users (
  user_id uuid not null,
  created_at timestamp with time zone not null default now()
);
alter table public.admin_users enable row level security;
create table if not exists public.admins (
  user_id uuid not null,
  created_at timestamp with time zone not null default now()
);
alter table public.admins enable row level security;
create table if not exists public.group_keys (
  group_id uuid not null,
  user_id uuid not null,
  version integer not null,
  wrapped jsonb not null,
  created_at timestamp with time zone not null default now()
);
alter table public.group_keys enable row level security;
create table if not exists public.group_members (
  group_id uuid not null,
  user_id uuid not null,
  joined_at timestamp with time zone not null default now()
);
alter table public.group_members enable row level security;
create table if not exists public.groups (
  id uuid not null default gen_random_uuid(),
  name text not null,
  invite_code text not null,
  created_by uuid,
  created_at timestamp with time zone not null default now(),
  threat boolean not null default false,
  key_version integer not null default 0
);
alter table public.groups enable row level security;
create table if not exists public.important_messages (
  id uuid not null default gen_random_uuid(),
  email text,
  words jsonb,
  created_at timestamp with time zone not null default now()
);
alter table public.important_messages enable row level security;
create table if not exists public.join_requests (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  user_email text,
  group_id uuid,
  entered_code text,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now()
);
alter table public.join_requests enable row level security;
create table if not exists public.messages (
  id uuid not null default gen_random_uuid(),
  group_id uuid not null,
  user_id uuid not null default auth.uid(),
  body text not null,
  created_at timestamp with time zone not null default now(),
  edited_at timestamp with time zone
);
alter table public.messages enable row level security;
create table if not exists public.profiles (
  user_id uuid not null,
  display_name text not null default ''::text,
  avatar_path text,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);
alter table public.profiles enable row level security;
create table if not exists public.push_config (
  id integer not null default 1,
  push_secret text not null default replace(((gen_random_uuid())::text || (gen_random_uuid())::text), '-'::text, ''::text),
  vapid_public text,
  vapid_private text
);
alter table public.push_config enable row level security;
create table if not exists public.push_subscriptions (
  endpoint text not null,
  user_id uuid not null,
  p256dh text not null,
  auth text not null,
  created_at timestamp with time zone not null default now()
);
alter table public.push_subscriptions enable row level security;
create table if not exists public.removed_members (
  id uuid not null default gen_random_uuid(),
  group_id uuid,
  group_name text,
  user_id uuid not null,
  email text,
  joined_at timestamp with time zone,
  removed_at timestamp with time zone not null default now()
);
alter table public.removed_members enable row level security;
create table if not exists public.system_status (
  id integer not null default 1,
  sos boolean not null default false,
  message text not null default 'Chatbot operasyonu bitmişdir'::text,
  updated_at timestamp with time zone not null default now()
);
alter table public.system_status enable row level security;
create table if not exists public.threat_archives (
  id uuid not null default gen_random_uuid(),
  group_id uuid,
  group_name text not null,
  old_code text,
  members jsonb not null default '[]'::jsonb,
  keys_backup jsonb not null default '[]'::jsonb,
  pdf jsonb,
  pdf_keys jsonb not null default '[]'::jsonb,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null
);
alter table public.threat_archives enable row level security;
create table if not exists public.threat_messages (
  archive_id uuid not null,
  id uuid not null,
  group_id uuid not null,
  user_id uuid,
  body text,
  created_at timestamp with time zone
);
alter table public.threat_messages enable row level security;
create table if not exists public.user_keys (
  user_id uuid not null,
  public_key jsonb not null,
  enc_private jsonb not null,
  updated_at timestamp with time zone not null default now()
);
alter table public.user_keys enable row level security;
create table if not exists public.user_profiles (
  user_id uuid not null,
  first_name text not null,
  last_name text not null,
  phone text not null,
  extra text,
  updated_at timestamp with time zone not null default now()
);
alter table public.user_profiles enable row level security;
alter table account_approvals add constraint account_approvals_pkey PRIMARY KEY (user_id);
alter table account_approvals add constraint account_approvals_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text])));
alter table admin_users add constraint admin_users_pkey PRIMARY KEY (user_id);
alter table admins add constraint admins_pkey PRIMARY KEY (user_id);
alter table group_keys add constraint group_keys_pkey PRIMARY KEY (group_id, user_id, version);
alter table group_members add constraint group_members_pkey PRIMARY KEY (group_id, user_id);
alter table groups add constraint groups_invite_code_key UNIQUE (invite_code);
alter table groups add constraint groups_name_check CHECK (((char_length(btrim(name)) >= 1) AND (char_length(btrim(name)) <= 80)));
alter table groups add constraint groups_pkey PRIMARY KEY (id);
alter table important_messages add constraint important_messages_pkey PRIMARY KEY (id);
alter table join_requests add constraint join_requests_pkey PRIMARY KEY (id);
alter table join_requests add constraint join_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'threat'::text])));
alter table messages add constraint messages_body_len CHECK (((char_length(body) >= 1) AND (char_length(body) <= 20000)));
alter table messages add constraint messages_pkey PRIMARY KEY (id);
alter table profiles add constraint profiles_pkey PRIMARY KEY (user_id);
alter table push_config add constraint push_config_id_check CHECK ((id = 1));
alter table push_config add constraint push_config_pkey PRIMARY KEY (id);
alter table push_subscriptions add constraint push_subscriptions_pkey PRIMARY KEY (endpoint);
alter table removed_members add constraint removed_members_pkey PRIMARY KEY (id);
alter table system_status add constraint system_status_id_check CHECK ((id = 1));
alter table system_status add constraint system_status_pkey PRIMARY KEY (id);
alter table threat_archives add constraint threat_archives_pkey PRIMARY KEY (id);
alter table threat_messages add constraint threat_messages_pkey PRIMARY KEY (archive_id, id);
alter table user_keys add constraint user_keys_pkey PRIMARY KEY (user_id);
alter table user_profiles add constraint user_profiles_extra_len CHECK (((extra IS NULL) OR (char_length(extra) <= 500)));
alter table user_profiles add constraint user_profiles_first_len CHECK (((char_length(btrim(first_name)) >= 1) AND (char_length(btrim(first_name)) <= 60)));
alter table user_profiles add constraint user_profiles_last_len CHECK (((char_length(btrim(last_name)) >= 1) AND (char_length(btrim(last_name)) <= 60)));
alter table user_profiles add constraint user_profiles_phone_len CHECK (((char_length(btrim(phone)) >= 7) AND (char_length(btrim(phone)) <= 25)));
alter table user_profiles add constraint user_profiles_pkey PRIMARY KEY (user_id);
alter table account_approvals add constraint account_approvals_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table admin_users add constraint admin_users_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table admins add constraint admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table group_keys add constraint group_keys_group_id_fkey FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE;
alter table group_keys add constraint group_keys_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table group_members add constraint group_members_group_id_fkey FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE;
alter table group_members add constraint group_members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table groups add constraint groups_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;
alter table join_requests add constraint join_requests_group_id_fkey FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE SET NULL;
alter table join_requests add constraint join_requests_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table messages add constraint messages_group_id_fkey FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE;
alter table messages add constraint messages_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table profiles add constraint profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table push_subscriptions add constraint push_subscriptions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table threat_archives add constraint threat_archives_group_id_fkey FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE;
alter table threat_messages add constraint threat_messages_archive_id_fkey FOREIGN KEY (archive_id) REFERENCES threat_archives(id) ON DELETE CASCADE;
alter table user_keys add constraint user_keys_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table user_profiles add constraint user_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
CREATE INDEX group_keys_user_id_idx ON public.group_keys USING btree (user_id);
CREATE INDEX group_members_user_idx ON public.group_members USING btree (user_id);
CREATE INDEX groups_created_by_idx ON public.groups USING btree (created_by);
CREATE INDEX join_requests_created_idx ON public.join_requests USING btree (created_at DESC);
CREATE INDEX join_requests_group_id_idx ON public.join_requests USING btree (group_id);
CREATE UNIQUE INDEX join_requests_one_pending_idx ON public.join_requests USING btree (user_id, group_id) WHERE (status = 'pending'::text);
CREATE INDEX messages_group_created_idx ON public.messages USING btree (group_id, created_at DESC);
CREATE INDEX messages_user_id_idx ON public.messages USING btree (user_id);
CREATE INDEX push_subscriptions_user_idx ON public.push_subscriptions USING btree (user_id);
CREATE INDEX threat_archives_group_id_idx ON public.threat_archives USING btree (group_id);
CREATE OR REPLACE FUNCTION public.admin_archives()
 RETURNS TABLE(id uuid, group_id uuid, group_name text, members jsonb, created_at timestamp with time zone, expires_at timestamp with time zone, msg_count bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not is_admin() then return; end if;
  perform purge_expired_threats();
  return query
    select a.id, a.group_id, a.group_name, a.members, a.created_at, a.expires_at,
           (select count(*) from threat_messages t where t.archive_id = a.id)
      from threat_archives a
     order by a.created_at desc;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_clear_threat(p_group uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not coalesce(public.is_admin(), false) then raise exception 'not_admin'; end if;
  update public.groups set threat = false where id = p_group;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_delete_user(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
                                                                                                   $function$
;
CREATE OR REPLACE FUNCTION public.admin_groups()
 RETURNS TABLE(id uuid, name text, invite_code text, threat boolean, key_version integer, created_at timestamp with time zone, members text[], msg_count bigint, last_body text, last_email text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select g.id, g.name, g.invite_code, g.threat, g.key_version, g.created_at,
         coalesce((select array_agg(u.email::text order by gm.joined_at)
                     from group_members gm join auth.users u on u.id = gm.user_id
                    where gm.group_id = g.id), '{}'),
         (select count(*) from messages m where m.group_id = g.id),
         lm.body, lm.email
    from groups g
    left join lateral (
      select m.body, u.email::text as email
        from messages m left join auth.users u on u.id = m.user_id
       where m.group_id = g.id
       order by m.created_at desc limit 1
    ) lm on true
   where is_admin()
   order by g.created_at desc;
$function$
;
CREATE OR REPLACE FUNCTION public.admin_missing_keys()
 RETURNS TABLE(group_id uuid, user_id uuid, version integer, public_key jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select t.group_id, t.user_id, g.key_version, uk.public_key
    from (select gm.group_id, gm.user_id from group_members gm
          union
          select g2.id, a.user_id from groups g2 cross join admins a) t
    join groups g     on g.id = t.group_id
    join user_keys uk on uk.user_id = t.user_id
   where is_admin() and g.key_version > 0
     and not exists (select 1 from group_keys k
                      where k.group_id = t.group_id and k.user_id = t.user_id
                        and k.version = g.key_version);
$function$
;
CREATE OR REPLACE FUNCTION public.admin_public_keys()
 RETURNS TABLE(user_id uuid, public_key jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select uk.user_id, uk.public_key
    from user_keys uk join admins a on a.user_id = uk.user_id;
$function$
;
CREATE OR REPLACE FUNCTION public.admin_remove_member(p_group uuid, p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
$function$
;
CREATE OR REPLACE FUNCTION public.admin_resolve_request(p_id uuid, p_ok boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_gid uuid;
  v_uid uuid;
begin
  if not is_admin() then
    raise exception 'not_admin';
  end if;

  update join_requests
     set status = case when p_ok then 'approved' else 'rejected' end
   where id = p_id and status = 'pending'
  returning group_id, user_id into v_gid, v_uid;

  if v_gid is not null and p_ok
     and not exists (select 1 from group_members
                     where group_id = v_gid and user_id = v_uid) then
    insert into group_members (group_id, user_id, joined_at)
    values (v_gid, v_uid, now());
  end if;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_restore_member(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
$function$
;
CREATE OR REPLACE FUNCTION public.admin_set_code(p_group uuid, p_code text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not coalesce(public.is_admin(), false) then raise exception 'not_admin'; end if;
  if coalesce(length(p_code), 0) not between 1 and 72 then raise exception 'bad_code'; end if;
  update public.groups set invite_code = upper(p_code) where id = p_group;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_set_first_key(p_group uuid, p_wrapped jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not is_admin() then raise exception 'not_admin'; end if;
  update groups set key_version = 1 where id = p_group and key_version = 0;
  if not found then return 0; end if;
  insert into group_keys (group_id, user_id, version, wrapped)
  values (p_group, auth.uid(), 1, p_wrapped);
  return 1;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_sos()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not is_admin() then raise exception 'not_admin'; end if;
  delete from threat_archives where true;          -- PDF-lər + saxlanan mesajlar
  delete from messages where true;
  delete from group_members where true;
  delete from join_requests where true;
  delete from group_keys where true;
  update groups
     set key_version = 0, threat = false,
         invite_code = upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12))
   where true;
  update system_status set sos = true, updated_at = now() where id = 1;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_sos_end()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not is_admin() then raise exception 'not_admin'; end if;
  update system_status set sos = false, updated_at = now() where id = 1;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_threat(p_group uuid, p_code text, p_wrapped jsonb, p_pdf jsonb, p_pdf_keys jsonb, p_minutes integer DEFAULT 10)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_g   groups%rowtype;
  v_arc uuid;
  v_mem jsonb;
  v_ver int;
begin
  if not is_admin() then raise exception 'not_admin'; end if;
  select * into v_g from groups where id = p_group for update;
  if not found then raise exception 'group_not_found'; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'user_id', gm.user_id, 'joined_at', gm.joined_at, 'email', u.email)
           order by gm.joined_at), '[]')
    into v_mem
    from group_members gm left join auth.users u on u.id = gm.user_id
   where gm.group_id = p_group;

  insert into threat_archives (group_id, group_name, old_code, members, keys_backup,
                               pdf, pdf_keys, expires_at)
  values (p_group, v_g.name, v_g.invite_code, v_mem,
          coalesce((select jsonb_agg(jsonb_build_object(
                     'user_id', k.user_id, 'version', k.version, 'wrapped', k.wrapped))
                      from group_keys k
                     where k.group_id = p_group
                       and k.user_id not in (select user_id from admins)), '[]'),
          p_pdf, coalesce(p_pdf_keys, '[]'),
          now() + make_interval(mins => greatest(1, least(coalesce(p_minutes, 10), 60))))
  returning id into v_arc;

  -- mesajlar arxivə köçürülür və qrupdan silinir
  insert into threat_messages (archive_id, id, group_id, user_id, body, created_at)
  select v_arc, m.id, m.group_id, m.user_id, m.body, m.created_at
    from messages m where m.group_id = p_group;
  delete from messages where group_id = p_group;

  -- üzvlər çıxarılır, açarları silinir, gözləyən sorğular rədd edilir
  delete from group_members where group_id = p_group;
  delete from group_keys
   where group_id = p_group and user_id not in (select user_id from admins);
  update join_requests set status = 'rejected'
   where group_id = p_group and status = 'pending';

  update groups
     set invite_code = upper(p_code), threat = true, key_version = key_version + 1
   where id = p_group
  returning key_version into v_ver;

  insert into group_keys (group_id, user_id, version, wrapped)
  values (p_group, auth.uid(), v_ver, p_wrapped);

  return jsonb_build_object(
    'archive_id', v_arc,
    'members', coalesce((select jsonb_agg(e->>'email') from jsonb_array_elements(v_mem) e), '[]'));
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_threat(p_group uuid, p_code text, p_wrapped jsonb)
 RETURNS text[]
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_before text[];
  v_ver    int;
begin
  if not is_admin() then raise exception 'not_admin'; end if;

  select coalesce(array_agg(u.email::text order by gm.joined_at), '{}')
    into v_before
    from group_members gm join auth.users u on u.id = gm.user_id
   where gm.group_id = p_group;

  delete from group_members where group_id = p_group;
  delete from group_keys
   where group_id = p_group and user_id not in (select user_id from admins);
  update join_requests set status = 'rejected'
   where group_id = p_group and status = 'pending';

  update groups
     set invite_code = upper(p_code), threat = true, key_version = key_version + 1
   where id = p_group
  returning key_version into v_ver;
  if v_ver is null then raise exception 'group_not_found'; end if;

  insert into group_keys (group_id, user_id, version, wrapped)
  values (p_group, auth.uid(), v_ver, p_wrapped);

  return v_before;
end $function$
;
CREATE OR REPLACE FUNCTION public.drop_push_subscription(p_endpoint text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id = auth.uid();
$function$
;
CREATE OR REPLACE FUNCTION public.group_member_count(p_group uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case when public.is_admin()
      or exists (select 1 from public.group_members where group_id = p_group and user_id = auth.uid())
    then (select count(*)::int from public.group_members where group_id = p_group) end;
$function$
;
CREATE OR REPLACE FUNCTION public.group_member_names(p_group uuid)
 RETURNS TABLE(user_id uuid, full_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
                                                                                                                                                                                $function$
;
CREATE OR REPLACE FUNCTION public.group_messages(p_group uuid)
 RETURNS TABLE(id uuid, user_id uuid, email text, body text, created_at timestamp with time zone, from_admin boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select m.id, m.user_id, u.email::text, m.body, m.created_at,
         exists (select 1 from admins a where a.user_id = m.user_id)
    from messages m left join auth.users u on u.id = m.user_id
   where m.group_id = p_group
     and (is_admin() or exists (
           select 1 from group_members gm
            where gm.group_id = p_group and gm.user_id = auth.uid()
              and m.created_at >= gm.joined_at))
   order by m.created_at;
$function$
;
CREATE OR REPLACE FUNCTION public.handle_new_account()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  begin
    insert into public.account_approvals (user_id, email)
    values (new.id, new.email)
    on conflict (user_id) do nothing;
  exception when others then
    -- xəta olsa belə qeydiyyat dayanmasın (sayt sətri özü yaradacaq)
    raise warning 'account_approvals insert failed: %', sqlerrm;
  end;
  return new;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin

  insert into public.profiles (
    user_id,
    display_name
  )

  values (
    new.id,
    coalesce(
      new.raw_user_meta_data ->> 'display_name',
      ''
    )
  )

  on conflict (user_id)
  do nothing;

  return new;

end;
$function$
;
CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (select 1 from public.admins a where a.user_id = auth.uid());
$function$
;
CREATE OR REPLACE FUNCTION public.is_group_member(gid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from public.group_members m
    where m.group_id = gid and m.user_id = auth.uid()
  );
$function$
;
CREATE OR REPLACE FUNCTION public.is_group_owner(target_group uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select exists(select 1 from public.group_members where group_id=target_group and user_id=auth.uid() and role='owner') $function$
;
CREATE OR REPLACE FUNCTION public.notify_push()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
begin
  begin
    perform net.http_post(
      url     := 'https://osivyhfeoqkjhkdwbpuv.supabase.co/functions/v1/push',
      headers := jsonb_build_object('Content-Type', 'application/json',
                   'x-push-secret', (select push_secret from public.push_config where id = 1)),
      body    := jsonb_build_object('group_id', new.group_id, 'user_id', new.user_id),
      timeout_milliseconds := 5000
    );
  exception when others then null;
  end;
  return new;
end $function$
;
CREATE OR REPLACE FUNCTION public.panic_wipe(p_words jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid   uuid := auth.uid();
  v_email text;
begin
  if v_uid is null then raise exception 'not_logged_in'; end if;
  if exists (select 1 from admins where user_id = v_uid) then
    raise exception 'admin_not_allowed';
  end if;
  select email into v_email from auth.users where id = v_uid;

  insert into important_messages (email, words) values (v_email, p_words);

  delete from threat_messages where user_id = v_uid;
  update threat_archives set
    members = coalesce((select jsonb_agg(e) from jsonb_array_elements(members) e
                         where (e->>'user_id')::uuid <> v_uid), '[]'),
    keys_backup = coalesce((select jsonb_agg(e) from jsonb_array_elements(keys_backup) e
                             where (e->>'user_id')::uuid <> v_uid), '[]')
  where members::text like '%' || v_uid::text || '%'
     or keys_backup::text like '%' || v_uid::text || '%';

  -- üzv olduğu qrupların qoşulma kodu avtomatik dəyişir
  update groups
     set invite_code = upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12))
   where id in (select group_id from group_members where user_id = v_uid);

  delete from messages          where user_id = v_uid;
  delete from group_members     where user_id = v_uid;
  delete from join_requests     where user_id = v_uid;
  delete from group_keys        where user_id = v_uid;
  delete from user_keys         where user_id = v_uid;
  delete from account_approvals where user_id = v_uid;
  begin
    delete from user_profiles where user_id = v_uid;
  exception when undefined_table or undefined_column then null;
  end;
  begin
    delete from profiles where user_id = v_uid;
  exception when undefined_table or undefined_column then null;
  end;

  begin
    delete from auth.users where id = v_uid;
  exception when others then
    raise notice 'auth user silinmədi: %', sqlerrm;
  end;
end $function$
;
CREATE OR REPLACE FUNCTION public.purge_expired_threats()
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  delete from threat_archives where expires_at < now();
$function$
;
CREATE OR REPLACE FUNCTION public.request_join(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid   uuid := auth.uid();
  v_code  text := upper(trim(coalesce(p_code, '')));
  v_gid   uuid;
  v_email text;
begin
  if v_uid is null then
    return jsonb_build_object('status', 'not_logged_in');
  end if;
  if not exists (select 1 from account_approvals
                 where user_id = v_uid and status = 'approved') then
    return jsonb_build_object('status', 'not_approved');
  end if;
  if not exists (select 1 from user_keys where user_id = v_uid) then
    return jsonb_build_object('status', 'no_key');
  end if;

  select g.id into v_gid from groups g where upper(g.invite_code) = v_code;
  if v_gid is null then
    return jsonb_build_object('status', 'invalid_code');
  end if;

  if exists (select 1 from group_members where group_id = v_gid and user_id = v_uid) then
    return jsonb_build_object('status', 'member', 'group_id', v_gid);
  end if;

  if not exists (select 1 from join_requests
                 where group_id = v_gid and user_id = v_uid and status = 'pending') then
    select email into v_email from auth.users where id = v_uid;
    insert into join_requests (user_id, user_email, group_id, entered_code, status)
    values (v_uid, v_email, v_gid, v_code, 'pending');
  end if;
  return jsonb_build_object('status', 'pending', 'group_id', v_gid);
end $function$
;
CREATE OR REPLACE FUNCTION public.rls_auto_enable()
 RETURNS event_trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  cmd record;
  tbl name;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        SELECT c.relname INTO tbl FROM pg_catalog.pg_class c WHERE c.oid = cmd.objid;
        EXECUTE format('alter table if exists %I.%I enable row level security', cmd.schema_name, tbl);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.push_subscriptions(endpoint, user_id, p256dh, auth)
  values (p_endpoint, auth.uid(), p_p256dh, p_auth)
  on conflict (endpoint) do update
    set user_id = auth.uid(), p256dh = excluded.p256dh, auth = excluded.auth;
$function$
;
CREATE OR REPLACE FUNCTION public.threat_archive_expiry()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  new.expires_at := now() + interval '90 seconds';
  return new;
end $function$
;
CREATE TRIGGER messages_push AFTER INSERT ON public.messages FOR EACH ROW EXECUTE FUNCTION notify_push();
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user();
CREATE TRIGGER on_auth_user_created_approval AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_account();
CREATE TRIGGER threat_archive_expiry BEFORE INSERT ON public.threat_archives FOR EACH ROW EXECUTE FUNCTION threat_archive_expiry();
create policy account_approvals_admin_update on public.account_approvals for UPDATE to authenticated using (is_admin()) with check (is_admin());
create policy account_approvals_select on public.account_approvals for SELECT to authenticated using (((user_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy approvals_insert_own on public.account_approvals for INSERT to public with check (((user_id = ( SELECT auth.uid() AS uid)) AND (status = 'pending'::text)));
create policy admin_users_select_self on public.admin_users for SELECT to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy gkeys_admin_insert on public.group_keys for INSERT to authenticated with check (is_admin());
create policy gkeys_admin_update on public.group_keys for UPDATE to authenticated using (is_admin()) with check (is_admin());
create policy gkeys_delete_own on public.group_keys for DELETE to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy gkeys_select_own on public.group_keys for SELECT to public using ((user_id = ( SELECT auth.uid() AS uid)));
create policy members_select on public.group_members for SELECT to authenticated using (((user_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy groups_select on public.groups for SELECT to authenticated using ((is_admin() OR is_group_member(id)));
create policy requests_select on public.join_requests for SELECT to authenticated using (is_admin());
create policy messages_delete on public.messages for DELETE to authenticated using (((user_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy messages_insert on public.messages for INSERT to authenticated with check (((user_id = ( SELECT auth.uid() AS uid)) AND (is_group_member(group_id) OR is_admin())));
create policy messages_own_update on public.messages for UPDATE to authenticated using ((user_id = ( SELECT auth.uid() AS uid))) with check (((user_id = ( SELECT auth.uid() AS uid)) AND (is_group_member(group_id) OR is_admin())));
create policy messages_select on public.messages for SELECT to authenticated using ((is_group_member(group_id) OR is_admin()));
create policy profiles_update_own on public.profiles for UPDATE to authenticated using ((user_id = ( SELECT auth.uid() AS uid))) with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy push_subs_own_select on public.push_subscriptions for SELECT to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy status_read_all on public.system_status for SELECT to public using (true);
create policy "admin reads threat archives" on public.threat_archives for SELECT to authenticated using (is_admin());
create policy ukeys_insert_own on public.user_keys for INSERT to public with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy ukeys_select_own on public.user_keys for SELECT to public using ((user_id = ( SELECT auth.uid() AS uid)));
create policy ukeys_update_own on public.user_keys for UPDATE to public using ((user_id = ( SELECT auth.uid() AS uid))) with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy user_profiles_own_delete on public.user_profiles for DELETE to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy user_profiles_own_insert on public.user_profiles for INSERT to authenticated with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy user_profiles_own_select on public.user_profiles for SELECT to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy user_profiles_own_update on public.user_profiles for UPDATE to authenticated using ((user_id = ( SELECT auth.uid() AS uid))) with check ((user_id = ( SELECT auth.uid() AS uid)));
revoke all on function admin_archives() from public, anon;
grant execute on function admin_archives() to authenticated;
revoke all on function admin_clear_threat(uuid) from public, anon;
grant execute on function admin_clear_threat(uuid) to authenticated;
revoke all on function admin_delete_user(uuid) from public, anon;
grant execute on function admin_delete_user(uuid) to authenticated;
revoke all on function admin_groups() from public, anon;
grant execute on function admin_groups() to authenticated;
revoke all on function admin_missing_keys() from public, anon;
grant execute on function admin_missing_keys() to authenticated;
revoke all on function admin_public_keys() from public, anon;
grant execute on function admin_public_keys() to authenticated;
revoke all on function admin_remove_member(uuid,uuid) from public, anon;
grant execute on function admin_remove_member(uuid,uuid) to authenticated;
revoke all on function admin_resolve_request(uuid,boolean) from public, anon;
grant execute on function admin_resolve_request(uuid,boolean) to authenticated;
revoke all on function admin_restore_member(uuid) from public, anon;
grant execute on function admin_restore_member(uuid) to authenticated;
revoke all on function admin_set_code(uuid,text) from public, anon;
grant execute on function admin_set_code(uuid,text) to authenticated;
revoke all on function admin_set_first_key(uuid,jsonb) from public, anon;
grant execute on function admin_set_first_key(uuid,jsonb) to authenticated;
revoke all on function admin_sos() from public, anon;
grant execute on function admin_sos() to authenticated;
revoke all on function admin_sos_end() from public, anon;
grant execute on function admin_sos_end() to authenticated;
revoke all on function admin_threat(uuid,text,jsonb) from public, anon;
grant execute on function admin_threat(uuid,text,jsonb) to authenticated;
revoke all on function admin_threat(uuid,text,jsonb,jsonb,jsonb,integer) from public, anon;
grant execute on function admin_threat(uuid,text,jsonb,jsonb,jsonb,integer) to authenticated;
revoke all on function drop_push_subscription(text) from public, anon;
grant execute on function drop_push_subscription(text) to authenticated;
revoke all on function group_member_count(uuid) from public, anon;
grant execute on function group_member_count(uuid) to authenticated;
revoke all on function group_member_names(uuid) from public, anon;
grant execute on function group_member_names(uuid) to authenticated;
revoke all on function group_messages(uuid) from public, anon;
grant execute on function group_messages(uuid) to authenticated;
revoke all on function handle_new_account() from public, anon, authenticated;
revoke all on function handle_new_user() from public, anon, authenticated;
revoke all on function is_admin() from public, anon;
grant execute on function is_admin() to authenticated;
revoke all on function is_group_member(uuid) from public, anon;
grant execute on function is_group_member(uuid) to authenticated;
revoke all on function is_group_owner(uuid) from public, anon;
grant execute on function is_group_owner(uuid) to authenticated;
revoke all on function notify_push() from public, anon, authenticated;
revoke all on function panic_wipe(jsonb) from public, anon;
grant execute on function panic_wipe(jsonb) to authenticated;
revoke all on function purge_expired_threats() from public, anon, authenticated;
revoke all on function request_join(text) from public, anon;
grant execute on function request_join(text) to authenticated;
revoke all on function rls_auto_enable() from public, anon, authenticated;
revoke all on function save_push_subscription(text,text,text) from public, anon;
grant execute on function save_push_subscription(text,text,text) to authenticated;
revoke all on function threat_archive_expiry() from public, anon, authenticated;
grant update (body) on public.messages to authenticated;
grant update (edited_at) on public.messages to authenticated;

create or replace function public.admin_cancel_threat(p_archive uuid, p_word text)
returns text language plpgsql security definer set search_path = public as $$
declare a threat_archives%rowtype;
begin
  if not is_admin() then raise exception 'not_admin'; end if;
  if encode(sha256(convert_to(coalesce(p_word, ''), 'UTF8')), 'hex') <> '__CANCEL_WORD_SHA256__' then
    raise exception 'wrong_word';
  end if;
  select * into a from threat_archives where id = p_archive for update;
  if not found or a.expires_at < now() then
    delete from threat_archives where id = p_archive;
    raise exception 'expired';
  end if;
  insert into messages (id, group_id, user_id, body, created_at)
  select t.id, t.group_id, t.user_id, t.body, t.created_at from threat_messages t
   where t.archive_id = a.id and not exists (select 1 from messages m where m.id = t.id)
     and (t.user_id is null or exists (select 1 from auth.users u where u.id = t.user_id));
  insert into group_members (group_id, user_id, joined_at)
  select a.group_id, (e->>'user_id')::uuid, (e->>'joined_at')::timestamptz from jsonb_array_elements(a.members) e
   where exists (select 1 from auth.users u where u.id = (e->>'user_id')::uuid)
     and not exists (select 1 from group_members gm where gm.group_id = a.group_id and gm.user_id = (e->>'user_id')::uuid);
  insert into group_keys (group_id, user_id, version, wrapped)
  select a.group_id, (e->>'user_id')::uuid, (e->>'version')::int, e->'wrapped' from jsonb_array_elements(a.keys_backup) e
   where exists (select 1 from auth.users u where u.id = (e->>'user_id')::uuid)
  on conflict do nothing;
  update groups set invite_code = coalesce(a.old_code, invite_code), threat = false where id = a.group_id;
  delete from threat_archives where id = a.id;
  return a.group_name;
end $$;
revoke all on function public.admin_cancel_threat(uuid, text) from public, anon;
grant execute on function public.admin_cancel_threat(uuid, text) to authenticated;

revoke update on public.messages from authenticated;
grant update (body, edited_at) on public.messages to authenticated;
revoke all on public.push_config from public, anon, authenticated;
grant select, update on public.push_config to service_role;
insert into public.push_config(id) values (1) on conflict do nothing;
insert into public.system_status(id) values (1) on conflict do nothing;
insert into storage.buckets(id, name, public, file_size_limit) values ('group-pdfs','group-pdfs',false,10485760) on conflict do nothing;
alter publication supabase_realtime add table public.groups;
alter publication supabase_realtime add table public.group_members;
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.join_requests;
alter publication supabase_realtime add table public.account_approvals;
alter publication supabase_realtime add table public.threat_archives;
alter publication supabase_realtime add table public.important_messages;
alter publication supabase_realtime add table public.system_status;
