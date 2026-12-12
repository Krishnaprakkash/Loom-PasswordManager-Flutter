-- ============================================
-- Loom: anonymous sign-in and admin roles
-- Run once on an existing project, after add_invites.sql.
-- (Already included in schema.sql for fresh projects.)
-- ============================================

begin;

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

commit;
