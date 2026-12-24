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

-- RLS only filters rows; the role also needs the table privilege.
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
