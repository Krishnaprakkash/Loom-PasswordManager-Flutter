-- ============================================
-- Loom — Password Vault Schema
-- Run this once on a fresh Supabase project
-- ============================================

-- ---- Tables ----

create table user_keys (
  user_id uuid primary key references auth.users(id) on delete cascade,
  public_key text not null,
  wrapped_private_key text not null,
  private_key_nonce text not null,
  kdf_salt text not null
);

create table vaults (
  id uuid primary key
);

create table vault_members (
  vault_id uuid not null references vaults(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  wrapped_vault_key text not null,
  primary key (vault_id, user_id)
);

create table vault_items (
  id uuid primary key,
  vault_id uuid not null references vaults(id) on delete cascade,
  ciphertext text not null,
  nonce text not null,
  updated_at timestamptz not null default now()
);

-- ---- Enable + force RLS on all tables ----

alter table user_keys enable row level security;
alter table user_keys force row level security;

alter table vaults enable row level security;
alter table vaults force row level security;

alter table vault_members enable row level security;
alter table vault_members force row level security;

alter table vault_items enable row level security;
alter table vault_items force row level security;

-- ---- Table privileges (RLS only filters rows) ----

grant select, insert, update on user_keys to authenticated;
grant select, insert on vaults to authenticated;
grant select, insert, delete on vault_members to authenticated;
grant select, insert, update, delete on vault_items to authenticated;

-- ---- Helper function: is_vault_member ----

create or replace function is_vault_member(p_vault_id uuid)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from vault_members
    where vault_id = p_vault_id
      and user_id = auth.uid()
  );
$$;

revoke all on function is_vault_member(uuid) from public;
grant execute on function is_vault_member(uuid) to authenticated;

-- ---- RLS Policies: user_keys ----

create policy "any authenticated user can read key material"
on user_keys for select
using (true);

create policy "user can insert own keys"
on user_keys for insert
with check (user_id = auth.uid());

create policy "user can update own keys"
on user_keys for update
using (user_id = auth.uid());

-- ---- RLS Policies: vaults ----

create policy "any authenticated user can create a vault"
on vaults for insert
with check (true);

create policy "vault members can read their vault"
on vaults for select
using (is_vault_member(id));

-- ---- RLS Policies: vault_members ----

create policy "member can read vault membership"
on vault_members for select
using (is_vault_member(vault_id));

create policy "member can add a member"
on vault_members for insert
with check (
  is_vault_member(vault_id)
  or not exists (
    select 1 from vault_members vm where vm.vault_id = vault_members.vault_id
  )
);

create policy "member can remove a member"
on vault_members for delete
using (is_vault_member(vault_id));

-- ---- RLS Policies: vault_items ----

create policy "member can read vault items"
on vault_items for select
using (is_vault_member(vault_id));

create policy "member can insert vault items"
on vault_items for insert
with check (is_vault_member(vault_id));

create policy "member can update vault items"
on vault_items for update
using (is_vault_member(vault_id));

create policy "member can delete vault items"
on vault_items for delete
using (is_vault_member(vault_id));

-- ---- Function: look up a user's public key by email (for Add Family Member) ----

create or replace function get_user_key_by_email(p_email text)
returns table(user_id uuid, public_key text)
language sql
security definer
set search_path = public
as $$
  select uk.user_id, uk.public_key
  from auth.users u
  join user_keys uk on uk.user_id = u.id
  where u.email = p_email;
$$;

revoke all on function get_user_key_by_email(text) from public;
grant execute on function get_user_key_by_email(text) to authenticated;

-- ---- Function: list vault member emails (for Add Family Member screen) ----

create or replace function get_vault_member_emails(p_vault_id uuid)
returns table(user_id uuid, email text)
language sql
security definer
set search_path = public
as $$
  select u.id, u.email
  from vault_members vm
  join auth.users u on u.id = vm.user_id
  where vm.vault_id = p_vault_id
    and is_vault_member(p_vault_id);
$$;

revoke all on function get_vault_member_emails(uuid) from public;
grant execute on function get_vault_member_emails(uuid) to authenticated;

-- ============================================
-- Loom — one-time family invite codes
-- Run once on an existing project (already included in schema.sql).
-- ============================================

create table vault_invites (
  id uuid primary key default gen_random_uuid(),
  vault_id uuid not null references vaults(id) on delete cascade,
  code_hash text not null unique,
  nonce text not null,
  wrapped_vault_key text not null,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '24 hours',
  used_at timestamptz,
  used_by uuid references auth.users(id) on delete set null
);

alter table vault_invites enable row level security;
alter table vault_invites force row level security;

grant insert on vault_invites to authenticated;

create policy "member can create an invite"
on vault_invites for insert
with check (is_vault_member(vault_id) and created_by = auth.uid());

create policy "member can read invites"
on vault_invites for select
using (is_vault_member(vault_id));

create policy "member can delete invites"
on vault_invites for delete
using (is_vault_member(vault_id));

-- ---- Does any vault exist yet? (first user creates it, others join) ----

create or replace function any_vault_exists()
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (select 1 from vaults);
$$;

revoke all on function any_vault_exists() from public, anon;
grant execute on function any_vault_exists() to authenticated;

-- ---- Close self-join: only invites or members can add to a vault ----
-- The old check read vault_members under RLS, so a non-member always saw
-- "no members yet" and could add themselves to any vault whose id they knew.

create or replace function vault_has_members(p_vault_id uuid)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (select 1 from vault_members where vault_id = p_vault_id);
$$;

revoke all on function vault_has_members(uuid) from public, anon;
grant execute on function vault_has_members(uuid) to authenticated;

drop policy "member can add a member" on vault_members;

create policy "member can add a member"
on vault_members for insert
with check (
  is_vault_member(vault_id)
  or (user_id = auth.uid() and not vault_has_members(vault_id))
);

-- ---- Invite lookup and redemption ----

create or replace function get_invite(p_code_hash text)
returns table(vault_id uuid, nonce text, wrapped_vault_key text)
language sql
security definer
set search_path = public
as $$
  select i.vault_id, i.nonce, i.wrapped_vault_key
  from vault_invites i
  where i.code_hash = p_code_hash
    and i.used_at is null
    and i.expires_at > now();
$$;

revoke all on function get_invite(text) from public, anon;
grant execute on function get_invite(text) to authenticated;

create or replace function redeem_invite(p_code_hash text, p_wrapped_vault_key text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_invite vault_invites%rowtype;
begin
  -- Row lock: two people redeeming the same code can't both succeed.
  select * into v_invite
  from vault_invites
  where code_hash = p_code_hash
    and used_at is null
    and expires_at > now()
  for update;

  if not found then
    raise exception 'invalid_invite';
  end if;

  if exists (select 1 from vault_members where user_id = auth.uid()) then
    raise exception 'already_member';
  end if;

  insert into vault_members (vault_id, user_id, wrapped_vault_key)
  values (v_invite.vault_id, auth.uid(), p_wrapped_vault_key);

  update vault_invites
  set used_at = now(), used_by = auth.uid()
  where id = v_invite.id;
end;
$$;

revoke all on function redeem_invite(text, text) from public, anon;
grant execute on function redeem_invite(text, text) to authenticated;

-- ============================================
-- Anonymous sign-in and admin roles (same as anonymous_auth.sql)
-- ============================================

-- ---- Roles ----

alter table vault_members
  add column role text not null default 'member'
  check (role in ('admin', 'member'));

alter table vault_invites
  add column grant_admin boolean not null default false;

create or replace function is_vault_admin(p_vault_id uuid)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from vault_members
    where vault_id = p_vault_id
      and user_id = auth.uid()
      and role = 'admin'
  );
$$;

revoke all on function is_vault_admin(uuid) from public, anon;
grant execute on function is_vault_admin(uuid) to authenticated;

-- ---- user_keys: own row only ----
-- Anyone who installs the app is now "authenticated", so other people's
-- wrapped private keys must not be readable.

drop policy "any authenticated user can read key material" on user_keys;

create policy "user can read own keys"
on user_keys for select
using (user_id = (select auth.uid()));

drop function if exists get_user_key_by_email(text);

-- ---- vault_members ----
-- Direct inserts only create the first member (the admin) of an empty vault.
-- Everyone else joins through redeem_invite().

drop policy "member can add a member" on vault_members;

create policy "creator can add themselves as admin"
on vault_members for insert
with check (
  user_id = (select auth.uid())
  and role = 'admin'
  and not vault_has_members(vault_id)
);

drop policy "member can remove a member" on vault_members;

create policy "admin or self can remove a member"
on vault_members for delete
using (is_vault_admin(vault_id) or user_id = (select auth.uid()));

-- ---- vault_invites: admins only ----

drop policy "member can create an invite" on vault_invites;
drop policy "member can read invites" on vault_invites;
drop policy "member can delete invites" on vault_invites;

create policy "admin can create an invite"
on vault_invites for insert
with check (is_vault_admin(vault_id) and created_by = (select auth.uid()));

create policy "admin can read invites"
on vault_invites for select
using (is_vault_admin(vault_id));

create policy "admin can delete invites"
on vault_invites for delete
using (is_vault_admin(vault_id));

create or replace function redeem_invite(p_code_hash text, p_wrapped_vault_key text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_invite vault_invites%rowtype;
begin
  -- Row lock: two people redeeming the same code can't both succeed.
  select * into v_invite
  from vault_invites
  where code_hash = p_code_hash
    and used_at is null
    and expires_at > now()
  for update;

  if not found then
    raise exception 'invalid_invite';
  end if;

  if exists (select 1 from vault_members where user_id = auth.uid()) then
    raise exception 'already_member';
  end if;

  insert into vault_members (vault_id, user_id, wrapped_vault_key, role)
  values (
    v_invite.vault_id,
    auth.uid(),
    p_wrapped_vault_key,
    case when v_invite.grant_admin then 'admin' else 'member' end
  );

  update vault_invites
  set used_at = now(), used_by = auth.uid()
  where id = v_invite.id;
end;
$$;

revoke all on function redeem_invite(text, text) from public, anon;
grant execute on function redeem_invite(text, text) to authenticated;

-- ---- Promote / demote ----

create or replace function set_member_role(p_vault_id uuid, p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Serialises role changes, so two admins can't demote each other at once.
  perform 1 from vaults where id = p_vault_id for update;

  if not is_vault_admin(p_vault_id) then
    raise exception 'not_admin';
  end if;

  if p_role = 'member' and not exists (
    select 1 from vault_members
    where vault_id = p_vault_id and role = 'admin' and user_id <> p_user_id
  ) then
    raise exception 'last_admin';
  end if;

  update vault_members set role = p_role
  where vault_id = p_vault_id and user_id = p_user_id;
end;
$$;

revoke all on function set_member_role(uuid, uuid, text) from public, anon;
grant execute on function set_member_role(uuid, uuid, text) to authenticated;

-- ---- Member list by name (anonymous users have no email) ----

drop function if exists get_vault_member_emails(uuid);

create or replace function get_vault_member_names(p_vault_id uuid)
returns table(user_id uuid, name text, role text)
language sql
security definer
set search_path = public
as $$
  select u.id,
         coalesce(u.raw_user_meta_data->>'display_name', u.email, 'Member')::text,
         vm.role
  from vault_members vm
  join auth.users u on u.id = vm.user_id
  where vm.vault_id = p_vault_id
    and is_vault_member(p_vault_id);
$$;

revoke all on function get_vault_member_names(uuid) from public, anon;
grant execute on function get_vault_member_names(uuid) to authenticated;

-- ============================================
-- Loom: sign back in with name + master password
-- Run once on an existing project, after anonymous_auth.sql.
-- (Already included in schema.sql for fresh projects.)
-- ============================================


-- auth_hash is a hash keyed by the master key. It proves knowledge of the
-- master password without letting the server decrypt anything.
alter table user_keys
  add column auth_hash text,
  add column login_failures int not null default 0,
  add column locked_until timestamptz;

-- ---- One vault only ----

-- Drop by command, not by name: older projects may name these differently.
do $$
declare p record;
begin
  for p in
    select tablename, policyname from pg_policies
    where schemaname = 'public'
      and ((tablename = 'vaults' and cmd in ('INSERT', 'ALL'))
        or (tablename = 'user_keys' and cmd in ('SELECT', 'ALL')))
  loop
    execute format('drop policy %I on %I', p.policyname, p.tablename);
  end loop;
end;
$$;

-- auth_hash must never be readable by other users.
create policy "user can read own keys"
on user_keys for select
using (user_id = (select auth.uid()));

create policy "create a vault only when none exists"
on vaults for insert
with check (not any_vault_exists());

-- ---- Sign in from a new anonymous account ----

-- Salts of the members with this name, so the app can derive the master key.
create or replace function get_login_salts(p_name text)
returns table(user_id uuid, kdf_salt text)
language sql
security definer
set search_path = public
as $$
  select uk.user_id, uk.kdf_salt
  from user_keys uk
  join auth.users u on u.id = uk.user_id
  where lower(trim(u.raw_user_meta_data->>'display_name')) = lower(trim(p_name))
    and uk.auth_hash is not null
    and exists (select 1 from vault_members vm where vm.user_id = uk.user_id);
$$;

revoke all on function get_login_salts(text) from public, anon;
grant execute on function get_login_salts(text) to authenticated;

-- Moves a member's keys and membership to the caller, if the hash matches.
-- Five wrong tries lock that member's sign-in for 15 minutes.
create or replace function claim_identity(p_user_id uuid, p_auth_hash text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_keys user_keys%rowtype;
begin
  if p_user_id = auth.uid()
     or exists (select 1 from vault_members where user_id = auth.uid()) then
    raise exception 'already_member';
  end if;

  -- Row lock: parallel guesses are counted one at a time.
  select * into v_keys
  from user_keys
  where user_id = p_user_id
  for update;

  if not found
     or v_keys.auth_hash is null
     or v_keys.locked_until > now()
     or not exists (select 1 from vault_members where user_id = p_user_id) then
    return false;
  end if;

  -- Returns instead of raising, so the failure count isn't rolled back.
  if v_keys.auth_hash is distinct from p_auth_hash then
    update user_keys
    set login_failures =
          case when login_failures >= 4 then 0 else login_failures + 1 end,
        locked_until =
          case when login_failures >= 4 then now() + interval '15 minutes' end
    where user_id = p_user_id;
    return false;
  end if;

  delete from user_keys where user_id = auth.uid();

  update user_keys
  set user_id = auth.uid(), login_failures = 0, locked_until = null
  where user_id = p_user_id;

  update vault_members
  set user_id = auth.uid()
  where user_id = p_user_id;

  return true;
end;
$$;

revoke all on function claim_identity(uuid, text) from public, anon;
grant execute on function claim_identity(uuid, text) to authenticated;

