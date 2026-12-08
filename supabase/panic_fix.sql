-- «Təhlükədəyəm» düzəlişi: UPDATE-ə WHERE əlavə edildi (pg_safeupdate bloklayırdı),
-- admin cədvəli admins-ə düzəldildi və qrup kodu avtomatik dəyişir;
-- və ad/telefon (user_profiles) silinməsi funksiyanın içinə köçürüldü.
create or replace function public.panic_wipe(p_words jsonb)
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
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

  -- üzv olduğu qrupların qoşulma kodu avtomatik dəyişir (köhnə kodla geri girilməsin)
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
end $function$;
