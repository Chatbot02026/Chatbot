-- Real push bildirişləri: tətbiq bağlı olsa da yeni mesajda telefona bildiriş gəlsin.
-- Supabase SQL Editor-də BİR DƏFƏ işə salın (təkrar işlətmək zərər vermir).
-- DİQQƏT: aşağıdakı  __PUSH_SECRET__  sözünü Edge Function secret-i PUSH_SECRET ilə EYNİ dəyərlə əvəz edin.

-- 1) Cihaz abunələri
create table if not exists public.push_subscriptions (
  endpoint   text primary key,
  user_id    uuid not null references auth.users(id) on delete cascade,
  p256dh     text not null,
  auth       text not null,
  created_at timestamptz not null default now()
);
create index if not exists push_subscriptions_user_idx on public.push_subscriptions(user_id);
alter table public.push_subscriptions enable row level security;

drop policy if exists push_subs_own_select on public.push_subscriptions;
create policy push_subs_own_select on public.push_subscriptions
  for select to authenticated using (user_id = auth.uid());

-- Yazmaq/silmək yalnız aşağıdakı funksiyalarla (eyni cihazda hesab dəyişəndə abunə yeni hesaba keçir)
create or replace function public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text)
returns void language sql security definer set search_path = public as $$
  insert into public.push_subscriptions(endpoint, user_id, p256dh, auth)
  values (p_endpoint, auth.uid(), p_p256dh, p_auth)
  on conflict (endpoint) do update
    set user_id = auth.uid(), p256dh = excluded.p256dh, auth = excluded.auth;
$$;

create or replace function public.drop_push_subscription(p_endpoint text)
returns void language sql security definer set search_path = public as $$
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id = auth.uid();
$$;

revoke all on function public.save_push_subscription(text, text, text) from public, anon;
revoke all on function public.drop_push_subscription(text) from public, anon;
grant execute on function public.save_push_subscription(text, text, text) to authenticated;
grant execute on function public.drop_push_subscription(text) to authenticated;

-- 2) Yeni mesajda Edge Function-ı çağır (mesaj yazılması heç vaxt bundan asılı deyil)
create extension if not exists pg_net with schema extensions;

create or replace function public.notify_push()
returns trigger language plpgsql security definer set search_path = public, extensions as $$
begin
  begin
    perform net.http_post(
      url     := 'https://osivyhfeoqkjhkdwbpuv.supabase.co/functions/v1/push',
      headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', '__PUSH_SECRET__'),
      body    := jsonb_build_object('group_id', new.group_id, 'user_id', new.user_id),
      timeout_milliseconds := 5000
    );
  exception when others then
    null;   -- push alınmasa belə mesaj normal yazılsın
  end;
  return new;
end;
$$;
revoke all on function public.notify_push() from public, anon, authenticated;

drop trigger if exists messages_push on public.messages;
create trigger messages_push after insert on public.messages
  for each row execute function public.notify_push();
