<p align="center">
  <img width="427" height="119" alt="image" src="https://github.com/user-attachments/assets/dfcf11aa-fd7a-479d-8c2b-5d23c8c33a27" />
</p>

<p align="center">
  A lightweight, end-to-end encrypted password vault built for a single family to securely share and sync logins across Android, Windows, and Linux.
</p>

---

<img width="1279" height="796" alt="image" src="https://github.com/user-attachments/assets/5faa344c-9aba-406b-85c1-f93ca2bb75bf" />

---

## Features

- Shared family vault — every member sees every item; only admins can invite people
- No email or account to create — just a name and a master password
- End-to-end encryption — the server never sees a plaintext password
- Two-layer unlock — a master password (rare) and your phone's screen lock (daily use)
- Offline-first — full read/write access with no internet connection, syncs automatically when back online
- Tags — organize items with `@tag` labels, create new tags and bulk-assign them, filter by tag
- Invite codes — a member generates a single-use code, valid for 24 hours, and the new member types it in
- Encrypted manual backup — export/import your whole vault as one encrypted file
- Manual sync button, in addition to automatic background sync
- Dark and light themes with a one-tap toggle

Deliberately **not** included: folders, categories, favorites, version history, audit logs, password health scoring, a password generator, browser extensions, autofill, TOTP, file attachments, or any multi-vault/enterprise features. This project stays small on purpose.

---

## How it works, briefly

Every item is encrypted on your device before it's ever sent anywhere. Your master password never leaves your device and is never stored — it's used to derive a key (via Argon2id) that unlocks your personal private key, which in turn unlocks the single shared Vault Key used to encrypt every item (XChaCha20-Poly1305, fresh random nonce every time). When you add a family member, the Vault Key is sealed specifically to their public key — it's never transmitted in a readable form. Supabase, the backend, only ever stores ciphertext.

---

## Tech stack

| Layer | Technology |
|---|---|
| Frontend | Flutter, Riverpod |
| Local storage | SQLite (offline-first cache) |
| Backend | Supabase (Auth + Postgres) |
| Encryption | `sodium` (libsodium bindings) — Argon2id, X25519, XChaCha20-Poly1305 |
| Platforms | Android, Windows, Linux |

---

## Setting up your own backend

Loom needs its own Supabase project — this repo does not include a shared backend. You'll create a free Supabase project, run one schema script, and connect your own build to it.

### 1. Create a Supabase project

Go to [supabase.com/dashboard](https://supabase.com/dashboard) and create a new project. Note your project's URL and anon/public key — you'll need both shortly (**Project Settings → API**).

### 2. Enable anonymous sign-ins

In your Supabase dashboard, under **Authentication**, turn on both "Allow new users to sign up" and "Allow anonymous sign-ins", and turn off the **Email** provider. Consider enabling rate limits or CAPTCHA protection. (The app doesn't send a CAPTCHA token, so leave CAPTCHA off unless you add one.)

A new anonymous account can't see anything until it redeems an invite code.

### 3. Run the schema

Open **SQL Editor → New query** in your Supabase dashboard, paste the entire contents of [`supabase/schema.sql`](./supabase/schema.sql), and run it. This creates all required tables, enables row-level security, and sets up the helper functions the app needs.

### 4. Create your `env.json`

In the project root, create a file named `env.json` (this file is gitignored — never commit it):

```json
{
  "SUPABASE_URL": "https://your-project-ref.supabase.co",
  "SUPABASE_KEY": "your-anon-public-key"
}
```

Use the **anon/public key** here, never the `service_role` key. The anon key is safe to compile into a client app — Row Level Security policies (already set up by the schema script) are what actually enforce access control, not secrecy of this key.

### 5. Run the app

```bash
flutter pub get
flutter run -d <device> --dart-define-from-file=env.json
```

Replace `<device>` with `linux`, `windows`, or a connected Android device ID (see `flutter devices`).

The first device to run against a fresh project creates the shared vault and becomes its admin.

---

## Adding more family members

1. They install the app, choose "New member? Join with an invite code", then enter their name and a master password.
2. An **admin** opens "Invite Family Member" and generates a code.
3. The new member types in the code and has full access to the shared vault.

The server never sees the code, only a hash of a key derived from it.

Admins can make other members admins. Keep at least two, so one can let the other back in.

## New phone or reinstall

Install the app and sign in with the same name and master password. Your membership and role move to the new install. Five wrong tries lock your sign-in for 15 minutes.

Members who joined before this feature must unlock with their master password once (not fingerprint) on their old install first.

## Forgotten master password

There is no password recovery. Reset the device (or reinstall), join as a new member, and redeem a new code from an admin. If every admin is locked out, promote someone in the Supabase SQL editor:

```sql
update vault_members set role = 'admin' where user_id = '<id>';
```

The ID is shown in the app under **Settings → About this device**.

## Upgrading from email sign-in

1. Turn on anonymous sign-ins (step 2 above), but leave the Email provider on until everyone has moved.
2. Run [`supabase/anonymous_auth.sql`](./supabase/anonymous_auth.sql) in the SQL editor. Run it once.
3. Make your own email account the admin:
   ```sql
   update vault_members set role = 'admin'
   where user_id = (select id from auth.users where email = '<your email>');
   ```
4. Update the app. Existing sessions keep working.
5. The admin moves first: turn on "Join as admin", generate a code and write it down, then **Settings → Reset This Device**, set a master password and redeem the code.
6. The admin generates a code for each other member, who updates, resets their device and redeems it.
7. Once **everyone** has moved, delete the old email accounts and turn off the Email provider. Do not delete them earlier.

---

## Upgrading to password sign-in

Run [`supabase/password_sign_in.sql`](./supabase/password_sign_in.sql) in the SQL editor once, then update the app.

---

## Building a release version

**Android:**
```bash
flutter build apk --release --dart-define-from-file=env.json
```
Output: `build/app/outputs/flutter-apk/app-release.apk`

**Linux:**
```bash
flutter build linux --release --dart-define-from-file=env.json
```
Output: `build/linux/x64/release/bundle/`

**Windows:**
```bash
flutter build windows --release --dart-define-from-file=env.json
```
Output: `build/windows/x64/runner/Release/`

Each build compiles your `env.json` credentials directly into the binary. If you want to switch which Supabase project a build points to, edit `env.json` and rebuild.

---

## Project structure

```
lib/
├── app/
├── core/
│   ├── crypto/       # Argon2id, keypair, seal/unseal, item encryption
│   ├── database/     # local SQLite cache
│   ├── network/      # Supabase config
│   └── theme/        # light/dark themes
├── features/
│   ├── auth/         # login, master password, device unlock, join vault
│   └── vault/
│       ├── models/
│       ├── repositories/
│       ├── services/
│       ├── screens/
│       └── widgets/
└── shared/
```

---

## Security notes

- Client-side encryption only — the server never has access to plaintext.
- Master password is never stored, transmitted, or cached in weak form.
- Each vault item is encrypted individually with a fresh nonce; the vault is never stored as one large blob.
- Vault Key revocation is intentionally simple — removing a member deletes their `vault_members` row rather than performing a full key rotation. Anyone previously given access could theoretically retain a copy of data they already decrypted before removal, same as any shared-secret system without rotation. This is an accepted trade-off for a small, trusted family group.
- This project has not been professionally audited. It's built carefully, using well-established cryptographic primitives (libsodium) rather than custom cryptography, but you should evaluate whether it meets your own risk tolerance before relying on it for highly sensitive secrets.

---
