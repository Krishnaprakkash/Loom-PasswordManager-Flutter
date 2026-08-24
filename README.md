<p align="center">
  <img width="427" height="119" alt="image" src="https://github.com/user-attachments/assets/dfcf11aa-fd7a-479d-8c2b-5d23c8c33a27" />
</p>

<p align="center">
  A lightweight, end-to-end encrypted password vault built for a single family to securely share and sync logins across Android, Windows, and Linux.
</p>

---

## Screenshots

<!--
  NOTE: GitHub strips <style> attributes (including border-radius) from README HTML
  for security reasons, so corners can't be rounded via markdown/HTML alone here.
  If you want rounded corners, pre-round them in the image file itself
  (export as PNG with transparent rounded corners in an image editor) before uploading.
-->

<img width="960" height="1104" alt="image" src="https://github.com/user-attachments/assets/e2c33315-7e02-42f2-9a9b-f167a53af342" />


---

## Features

- Shared family vault — every member sees every item, no roles or permissions
- End-to-end encryption — the server never sees a plaintext password
- Two-layer unlock — a master password (rare) and a 4-digit PIN (daily use)
- Offline-first — full read/write access with no internet connection, syncs automatically when back online
- Tags — organize items with `@tag` labels, create new tags and bulk-assign them, filter by tag
- Add Family Member flow — invite others by email once they've set up their own account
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

### 2. Disable public sign-ups

Loom expects accounts to be created manually by a family admin, not via public self-signup.

In your Supabase dashboard: **Authentication → Settings**, turn off "Allow new users to sign up."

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

### 5. Create your first account

In your Supabase dashboard: **Authentication → Users → Add user**. Enter an email and password, and tick **Auto Confirm**. This is the account you'll sign in with first — running the app for the first time against a brand-new project will automatically create the shared vault and make this account its first member.

### 6. Run the app

```bash
flutter pub get
flutter run -d <device> --dart-define-from-file=env.json
```

Replace `<device>` with `linux`, `windows`, or a connected Android device ID (see `flutter devices`).

---

## Adding more family members

1. Create their Supabase Auth account manually (same as step 5 above — public sign-up is disabled by design).
2. They install the app and log in. They'll complete their own master password + PIN setup, then see a message asking them to wait to be added.
3. An **existing** vault member opens the app, taps the "add member" icon, and enters the new person's email.
4. The new member logs in again — they now have full access to the shared vault.

No one can access vault data until an existing member explicitly adds them. This manual step is the entire approval process — there's no separate invite/accept system.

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
│   ├── auth/         # login, master password, PIN setup/unlock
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
