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