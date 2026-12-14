-- ============================================
-- Loom: sign back in with name + master password
-- Run once on an existing project, after anonymous_auth.sql.
-- (Already included in schema.sql for fresh projects.)
-- ============================================

begin;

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

commit;
