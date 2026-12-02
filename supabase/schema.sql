begin;

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text not null default '',
  phone_number text,
  avatar_path text,
  bio text not null default '',
  terms_accepted boolean not null default false,
  terms_version text,
  terms_accepted_at timestamptz,
  privacy_policy_version text,
  privacy_accepted_at timestamptz,
  is_online boolean not null default false,
  last_seen_at timestamptz,
  last_seen_visibility text not null default 'contacts'
    check (last_seen_visibility in ('everyone','contacts','nobody')),
  profile_photo_visibility text not null default 'everyone'
    check (profile_photo_visibility in ('everyone','contacts','nobody')),
  bio_visibility text not null default 'everyone'
    check (bio_visibility in ('everyone','contacts','nobody')),
  read_receipts_enabled boolean not null default true,
  call_privacy text not null default 'everyone'
    check (call_privacy in ('everyone','contacts','nobody')),
  group_invite_privacy text not null default 'contacts'
    check (group_invite_privacy in ('everyone','contacts','nobody')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_username_check check (username is null or username ~ '^[a-zA-Z0-9_]{3,32}$'),
  constraint profiles_consent_check check (
    not terms_accepted or (
      terms_version is not null and terms_accepted_at is not null
      and privacy_policy_version is not null and privacy_accepted_at is not null
    )
  )
);

create table if not exists public.blocked_users (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  conversation_type text not null default 'direct' check (conversation_type in ('direct','group')),
  title text,
  photo_path text,
  created_by uuid not null references public.profiles(id) on delete restrict,
  last_message_id uuid,
  last_message_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (conversation_type <> 'group' or title is not null)
);

create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','member')),
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  is_muted boolean not null default false,
  is_archived boolean not null default false,
  is_pinned boolean not null default false,
  last_read_at timestamptz,
  primary key (conversation_id,user_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete restrict,
  message_type text not null default 'text'
    check (message_type in ('text','image','video','file','audio','system')),
  body text,
  media_bucket text,
  media_path text,
  media_mime_type text,
  media_size_bytes bigint,
  reply_to_message_id uuid references public.messages(id) on delete set null,
  client_message_id uuid,
  edited_at timestamptz,
  deleted_for_everyone_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    (message_type = 'text' and body is not null and length(body) > 0)
    or (message_type in ('image','video','file','audio') and media_path is not null)
    or message_type = 'system'
  ),
  check (media_size_bytes is null or media_size_bytes > 0),
  check (media_bucket is null or media_bucket = 'chat-media')
);

alter table public.messages drop constraint if exists messages_check;
alter table public.messages add constraint messages_content_check check (
  deleted_for_everyone_at is not null
  or (message_type = 'text' and body is not null and length(body) > 0)
  or (message_type in ('image','video','file','audio') and media_path is not null)
  or message_type = 'system'
);

create unique index if not exists messages_sender_client_id_idx
  on public.messages(sender_id,client_message_id) where client_message_id is not null;
create index if not exists messages_conversation_created_idx
  on public.messages(conversation_id,created_at desc);
create index if not exists members_user_active_idx
  on public.conversation_members(user_id,left_at);
create index if not exists conversations_last_activity_idx
  on public.conversations(last_message_at desc nulls last);

create table if not exists public.message_receipts (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  delivered_at timestamptz,
  read_at timestamptz,
  primary key (message_id,user_id),
  check (read_at is null or delivered_at is not null)
);

create table if not exists public.message_user_deletions (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  deleted_at timestamptz not null default now(),
  primary key (message_id,user_id)
);

create table if not exists public.calls (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  caller_id uuid not null references public.profiles(id) on delete restrict,
  callee_id uuid not null references public.profiles(id) on delete restrict,
  call_type text not null check (call_type in ('audio','video')),
  status text not null default 'incoming'
    check (status in ('incoming','ringing','accepted','rejected','ended','missed','busy','failed')),
  started_at timestamptz not null default now(),
  accepted_at timestamptz,
  ended_at timestamptz,
  ended_by uuid references public.profiles(id) on delete set null,
  end_reason text,
  check (caller_id <> callee_id)
);

create table if not exists public.call_signals (
  id uuid primary key default gen_random_uuid(),
  call_id uuid not null references public.calls(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  signal_type text not null check (signal_type in ('offer','answer','ice','hangup','reject','busy')),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists call_signals_call_created_idx on public.call_signals(call_id,created_at);

create or replace function public.is_conversation_member(p_conversation uuid, p_user uuid default auth.uid())
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists(select 1 from public.conversation_members cm
    where cm.conversation_id = p_conversation and cm.user_id = p_user and cm.left_at is null);
$$;

create or replace function public.is_blocked_between(p_a uuid,p_b uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists(select 1 from public.blocked_users b
    where (b.blocker_id=p_a and b.blocked_id=p_b) or (b.blocker_id=p_b and b.blocked_id=p_a));
$$;

create or replace function public.are_contacts(p_a uuid,p_b uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists(
    select 1 from public.conversation_members a
    join public.conversation_members b on b.conversation_id=a.conversation_id
    join public.conversations c on c.id=a.conversation_id
    where a.user_id=p_a and b.user_id=p_b and a.left_at is null and b.left_at is null
      and c.conversation_type='direct'
  );
$$;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  accepted boolean;
  terms text;
  privacy text;
begin
  accepted := coalesce((new.raw_user_meta_data->>'terms_accepted')::boolean,false);
  terms := nullif(new.raw_user_meta_data->>'terms_version','');
  privacy := nullif(new.raw_user_meta_data->>'privacy_policy_version','');
  if not accepted or terms is null or privacy is null then
    raise exception 'Acceptance of terms and privacy policy is required';
  end if;
  insert into public.profiles(id,display_name,username,phone_number,terms_accepted,
    terms_version,terms_accepted_at,privacy_policy_version,privacy_accepted_at)
  values(new.id,coalesce(new.raw_user_meta_data->>'display_name',''),
    nullif(new.raw_user_meta_data->>'username',''),new.phone,true,terms,now(),privacy,now())
  on conflict(id) do nothing;
  return new;
end;
$$;

drop trigger if exists nabd_auth_user_created on auth.users;
create trigger nabd_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.create_direct_conversation(p_other_user uuid)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_id uuid;
begin
  if v_me is null or p_other_user is null or p_other_user = v_me then
    raise exception 'Invalid conversation participants';
  end if;
  if public.is_blocked_between(v_me,p_other_user) then
    raise exception 'A blocked relationship prevents starting this conversation';
  end if;
  select c.id into v_id
  from public.conversations c
  join public.conversation_members a on a.conversation_id=c.id and a.user_id=v_me and a.left_at is null
  join public.conversation_members b on b.conversation_id=c.id and b.user_id=p_other_user and b.left_at is null
  where c.conversation_type='direct'
  limit 1;
  if v_id is not null then return v_id; end if;

  insert into public.conversations(conversation_type,created_by) values('direct',v_me) returning id into v_id;
  insert into public.conversation_members(conversation_id,user_id,role)
    values(v_id,v_me,'owner'),(v_id,p_other_user,'member');
  return v_id;
end;
$$;

create or replace function public.find_user_by_username(p_username text)
returns table(user_id uuid, username text, display_name text)
language sql stable security definer set search_path = ''
as $$
  select p.id,p.username,p.display_name from public.profiles p
  where lower(p.username)=lower(trim(p_username))
    and p.id <> auth.uid()
    and not public.is_blocked_between(auth.uid(),p.id)
  limit 1;
$$;

create or replace function public.mark_conversation_read(p_conversation_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_conversation_member(p_conversation_id,auth.uid()) then
    raise exception 'Not a conversation member';
  end if;
  update public.message_receipts r
    set delivered_at=coalesce(r.delivered_at,now()), read_at=now()
  from public.messages m
  where r.message_id=m.id and m.conversation_id=p_conversation_id
    and r.user_id=auth.uid();
  update public.conversation_members
    set last_read_at=now()
  where conversation_id=p_conversation_id and user_id=auth.uid();
end;
$$;

create or replace function public.validate_message_insert()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.sender_id <> auth.uid() then raise exception 'Invalid sender'; end if;
  if not public.is_conversation_member(new.conversation_id,new.sender_id) then
    raise exception 'Not a conversation member';
  end if;
  if exists(
    select 1 from public.conversation_members cm
    where cm.conversation_id=new.conversation_id and cm.user_id<>new.sender_id
      and cm.left_at is null and public.is_blocked_between(new.sender_id,cm.user_id)
  ) then raise exception 'Blocked users cannot exchange messages'; end if;
  if new.reply_to_message_id is not null and not exists(
    select 1 from public.messages m where m.id=new.reply_to_message_id
      and m.conversation_id=new.conversation_id
  ) then raise exception 'Reply must be in the same conversation'; end if;
  return new;
end;
$$;
drop trigger if exists messages_validate_insert on public.messages;
create trigger messages_validate_insert before insert on public.messages
for each row execute function public.validate_message_insert();

create or replace function public.update_conversation_activity()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  update public.conversations set last_message_id=new.id,
    last_message_at=new.created_at,updated_at=now() where id=new.conversation_id;
  insert into public.message_receipts(message_id,user_id)
  select new.id,cm.user_id from public.conversation_members cm
  where cm.conversation_id=new.conversation_id and cm.user_id<>new.sender_id and cm.left_at is null
  on conflict do nothing;
  return new;
end;
$$;
drop trigger if exists messages_after_insert on public.messages;
create trigger messages_after_insert after insert on public.messages
for each row execute function public.update_conversation_activity();

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = ''
as $$ begin new.updated_at=now(); return new; end; $$;
drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at before update on public.profiles
for each row execute function public.touch_updated_at();

alter table public.profiles enable row level security;
alter table public.blocked_users enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_receipts enable row level security;
alter table public.message_user_deletions enable row level security;
alter table public.calls enable row level security;
alter table public.call_signals enable row level security;

drop policy if exists profiles_read_self on public.profiles;
create policy profiles_read_self on public.profiles for select to authenticated using(id=auth.uid());
drop policy if exists profiles_insert_self on public.profiles;
create policy profiles_insert_self on public.profiles for insert to authenticated
with check(id=auth.uid() and terms_accepted=true and terms_version is not null
  and terms_accepted_at is not null and privacy_policy_version is not null and privacy_accepted_at is not null);
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update to authenticated
using(id=auth.uid()) with check(id=auth.uid() and terms_accepted=true);

drop policy if exists blocks_select_own on public.blocked_users;
create policy blocks_select_own on public.blocked_users for select to authenticated using(blocker_id=auth.uid());
drop policy if exists blocks_insert_own on public.blocked_users;
create policy blocks_insert_own on public.blocked_users for insert to authenticated
with check(blocker_id=auth.uid() and blocked_id<>auth.uid());
drop policy if exists blocks_delete_own on public.blocked_users;
create policy blocks_delete_own on public.blocked_users for delete to authenticated using(blocker_id=auth.uid());

drop policy if exists conversations_select_member on public.conversations;
create policy conversations_select_member on public.conversations for select to authenticated
using(public.is_conversation_member(id));
drop policy if exists conversations_insert_self on public.conversations;
create policy conversations_insert_self on public.conversations for insert to authenticated with check(created_by=auth.uid());
drop policy if exists conversations_update_admin on public.conversations;
create policy conversations_update_admin on public.conversations for update to authenticated
using(exists(select 1 from public.conversation_members cm where cm.conversation_id=id
  and cm.user_id=auth.uid() and cm.role in ('owner','admin') and cm.left_at is null))
with check(exists(select 1 from public.conversation_members cm where cm.conversation_id=id
  and cm.user_id=auth.uid() and cm.role in ('owner','admin') and cm.left_at is null));

drop policy if exists members_select_member on public.conversation_members;
create policy members_select_member on public.conversation_members for select to authenticated
using(public.is_conversation_member(conversation_id));
drop policy if exists members_insert_creator on public.conversation_members;
create policy members_insert_creator on public.conversation_members for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.conversations c
  where c.id=conversation_id and c.created_by=auth.uid()));
drop policy if exists members_update_self on public.conversation_members;
create policy members_update_self on public.conversation_members for update to authenticated
using(user_id=auth.uid()) with check(user_id=auth.uid());

drop policy if exists messages_select_member on public.messages;
create policy messages_select_member on public.messages for select to authenticated
using(public.is_conversation_member(conversation_id)
  and not exists(select 1 from public.message_user_deletions d where d.message_id=id and d.user_id=auth.uid()));
drop policy if exists messages_insert_member on public.messages;
create policy messages_insert_member on public.messages for insert to authenticated
with check(sender_id=auth.uid() and public.is_conversation_member(conversation_id));
drop policy if exists messages_update_sender on public.messages;
create policy messages_update_sender on public.messages for update to authenticated
using(sender_id=auth.uid() and deleted_for_everyone_at is null)
with check(sender_id=auth.uid());

drop policy if exists receipts_select_participant on public.message_receipts;
create policy receipts_select_participant on public.message_receipts for select to authenticated
using(user_id=auth.uid() or exists(select 1 from public.messages m where m.id=message_id and m.sender_id=auth.uid()));
drop policy if exists receipts_update_recipient on public.message_receipts;
create policy receipts_update_recipient on public.message_receipts for update to authenticated
using(user_id=auth.uid()) with check(user_id=auth.uid());

drop policy if exists deletions_select_self on public.message_user_deletions;
create policy deletions_select_self on public.message_user_deletions for select to authenticated using(user_id=auth.uid());
drop policy if exists deletions_insert_self on public.message_user_deletions;
create policy deletions_insert_self on public.message_user_deletions for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.messages m
  where m.id=message_id and public.is_conversation_member(m.conversation_id)));
drop policy if exists deletions_delete_self on public.message_user_deletions;
create policy deletions_delete_self on public.message_user_deletions for delete to authenticated using(user_id=auth.uid());

drop policy if exists calls_select_participants on public.calls;
create policy calls_select_participants on public.calls for select to authenticated
using(caller_id=auth.uid() or callee_id=auth.uid());
drop policy if exists calls_insert_caller on public.calls;
create policy calls_insert_caller on public.calls for insert to authenticated
with check(caller_id=auth.uid() and public.is_conversation_member(conversation_id)
  and exists(select 1 from public.conversation_members cm where cm.conversation_id=conversation_id
    and cm.user_id=callee_id and cm.left_at is null)
  and not public.is_blocked_between(caller_id,callee_id));
drop policy if exists calls_update_participant on public.calls;
create policy calls_update_participant on public.calls for update to authenticated
using(caller_id=auth.uid() or callee_id=auth.uid())
with check(caller_id=auth.uid() or callee_id=auth.uid());

drop policy if exists signals_select_participants on public.call_signals;
create policy signals_select_participants on public.call_signals for select to authenticated
using(exists(select 1 from public.calls c where c.id=call_id
  and (c.caller_id=auth.uid() or c.callee_id=auth.uid())));
drop policy if exists signals_insert_participant on public.call_signals;
create policy signals_insert_participant on public.call_signals for insert to authenticated
with check(sender_id=auth.uid() and exists(select 1 from public.calls c where c.id=call_id
  and (c.caller_id=auth.uid() or c.callee_id=auth.uid())));

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('chat-media','chat-media',false,104857600,
  array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime',
    'audio/aac','audio/mpeg','audio/mp4','audio/ogg','audio/webm',
    'application/pdf','application/zip','text/plain'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,
  allowed_mime_types=excluded.allowed_mime_types;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('avatars','avatars',false,10485760,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,
  allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists chat_media_upload_member on storage.objects;
create policy chat_media_upload_member on storage.objects for insert to authenticated
with check(bucket_id='chat-media'
  and (storage.foldername(name))[2]=auth.uid()::text
  and public.is_conversation_member(((storage.foldername(name))[1])::uuid));
drop policy if exists chat_media_read_member on storage.objects;
create policy chat_media_read_member on storage.objects for select to authenticated
using(bucket_id='chat-media'
  and public.is_conversation_member(((storage.foldername(name))[1])::uuid));
drop policy if exists chat_media_delete_owner on storage.objects;
create policy chat_media_delete_owner on storage.objects for delete to authenticated
using(bucket_id='chat-media' and (storage.foldername(name))[2]=auth.uid()::text
  and public.is_conversation_member(((storage.foldername(name))[1])::uuid));
drop policy if exists avatar_upload_self on storage.objects;
create policy avatar_upload_self on storage.objects for insert to authenticated
with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists avatar_read_authenticated on storage.objects;
create policy avatar_read_authenticated on storage.objects for select to authenticated using(bucket_id='avatars');
drop policy if exists avatar_delete_self on storage.objects;
create policy avatar_delete_self on storage.objects for delete to authenticated
using(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);

alter table public.messages replica identity full;
alter table public.message_receipts replica identity full;
alter table public.calls replica identity full;
alter table public.call_signals replica identity full;
do $$
begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime') then
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='messages') then
      alter publication supabase_realtime add table public.messages;
    end if;
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='message_receipts') then
      alter publication supabase_realtime add table public.message_receipts;
    end if;
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='calls') then
      alter publication supabase_realtime add table public.calls;
    end if;
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='call_signals') then
      alter publication supabase_realtime add table public.call_signals;
    end if;
  end if;
end $$;

grant usage on schema public to authenticated;
grant select,insert,update on public.profiles to authenticated;
grant select,insert,delete on public.blocked_users to authenticated;
grant select,insert,update on public.conversations to authenticated;
grant select,insert,update on public.conversation_members to authenticated;
grant select,insert,update on public.messages to authenticated;
grant select,update on public.message_receipts to authenticated;
grant select,insert,delete on public.message_user_deletions to authenticated;
grant select,insert,update on public.calls to authenticated;
grant select,insert on public.call_signals to authenticated;
grant execute on function public.create_direct_conversation(uuid) to authenticated;
grant execute on function public.find_user_by_username(text) to authenticated;
grant execute on function public.mark_conversation_read(uuid) to authenticated;
grant execute on function public.is_conversation_member(uuid,uuid) to authenticated;
grant execute on function public.is_blocked_between(uuid,uuid) to authenticated;
grant execute on function public.are_contacts(uuid,uuid) to authenticated;

commit;


-- Presence and typing support (also deployed by migration).
create table if not exists public.user_devices (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 device_name text not null, platform text not null, session_id uuid,
 created_at timestamptz not null default now(),
 last_active_at timestamptz not null default now(), revoked_at timestamptz
);
create table if not exists public.user_presence (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 is_online boolean not null default false,
 last_seen_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.typing_indicators (
 conversation_id uuid not null references public.conversations(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 is_typing boolean not null default false,
 updated_at timestamptz not null default now(),
 primary key(conversation_id,user_id)
);
alter table public.user_devices enable row level security;
alter table public.user_presence enable row level security;
alter table public.typing_indicators enable row level security;
