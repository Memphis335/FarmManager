# Farm Manager

Production-oriented, **offline-first** workforce and recurring task app (Flutter + Supabase/PostgreSQL).

| Layer | Location |
|--------|-----------|
| **Mobile client** | Repository root — `lib/`, `android/`, `ios/`, `pubspec.yaml` |
| **Backend / DB** | [`backend/`](./backend/) — Docker Postgres, Supabase migrations, RLS |

## Architecture

```mermaid
flowchart LR
  subgraph client [Flutter client]
    UI[BLoC + go_router]
    Isar[(Isar local DB)]
    Sync[OfflineSyncService]
  end
  subgraph cloud [Supabase]
    Auth[Auth OTP / Google]
    PG[(PostgreSQL + RLS)]
    S3[Storage task-proofs]
  end
  UI --> Isar
  UI --> Auth
  Sync --> Isar
  Sync --> PG
  Sync --> S3
  UI --> PG
```

### Client modules

- `lib/core/` — theme, router, Isar, connectivity sync, session  
- `lib/features/auth/` — login, invite deep link (`/invite?token=`), profile  
- `lib/features/business/` — tenant switcher, employee directory, invites  
- `lib/features/tasks/` — builder, manager dashboard, employee “My Day”, proof capture  

### Backend

Multi-tenant RLS on `businesses`, `business_memberships`, `tasks`, `task_completions`, and `invitations`. See [`backend/README.md`](./backend/README.md).

## Prerequisites

- Flutter stable (Dart 3+)  
- Docker Desktop (local Postgres)  
- Supabase project or [Supabase CLI](https://supabase.com/docs/guides/cli) for full Auth/Storage  

## Run locally (Supabase + Flutter)

Requires Docker Desktop and Node.js (`npx`).

```powershell
.\scripts\start-local.ps1
flutter pub get
flutter run -d chrome --web-port=8080 --dart-define-from-file=env/dart_defines.json
```

The script starts the local Supabase stack (API `http://127.0.0.1:54321`, Studio, Inbucket mail) and writes `env/dart_defines.json` with the API URL and anon key. Auth redirects are allow-listed for `http://localhost:8080`.

Sign-in mail is in Mailpit (usually `http://127.0.0.1:54324`). Use the 6-digit code on the login screen.

Seeded workspace **North Pasture Farm** (applied by `supabase start` / `supabase db reset` via `backend/supabase/seed.sql`):

| Email | Role |
|---|---|
| `mara.admin@farm.test` | Owner — create tasks, invite teammates |
| `sam.fields@farm.test` | Employee — view and complete assigned tasks |
| `jordan.crew@farm.test` | Employee — view and complete assigned tasks |

Schema-only Postgres without Auth is still `cd backend; docker compose up -d`. Use the Supabase stack above when you need login.

Deep links: configure `/invite?token=...` on your domain or custom scheme to match `go_router` (`AppRouter.invitePath`). Task links from a notification use `/tasks/<task id>`.

## Notifications

The inbox is at `/inbox` (bell on the app bar, Inbox in the desktop nav). It reads `notifications` for the signed-in user and subscribes to Supabase realtime. Tapping a row marks it read and opens the task when `task_id` is set. Mark all read stamps every unread row.

Account settings persist **Task reminders**, **Team updates**, and **Daily summary** in `notification_preferences`. `notify_user` skips a row when that category is off. Reminders default on, team updates default on, daily summary defaults off.

Push is optional. With the Firebase dart-defines unset, the app does not call `Firebase.initializeApp` and everything else still runs. See [backend/README.md](./backend/README.md) for the Edge Function, webhook, and reminder schedule.

## Local database

```bash
cd backend
docker compose up -d
```

## Tests

```bash
flutter test
```

## Key packages

`flutter_bloc`, `go_router`, `supabase_flutter`, `google_sign_in`, `isar`, `connectivity_plus`, `image_picker`, `hand_signature`, `geolocator`

## Google sign-in

Email OTP and magic links stay as they are. Sign-in is email and Google; there is no SMS login. The Google button is hidden until the client IDs below are set, so a build without them still signs in with email.

Android and iOS use `google_sign_in` and `supabase.auth.signInWithIdToken`. Web (and desktop) use `supabase.auth.signInWithOAuth` and return to `/login`, or to `/invite?token=` when the person opened an invite. Web uses path URLs, so that `/invite?token=` route survives the auth redirect (`?code=` or `#access_token`). A new account with no business and no pending invitation is sent to `/onboard`. An outstanding invitation is opened on `/invite?token=` first, including when the person signs in later and `get_pending_invitation_for_current_user` finds one for their email. Signing in does not skip the accept screen.

`skip_nonce_check` is on because the iOS Google SDK can put a nonce in the ID token that the app cannot read. Leave it on in the hosted dashboard as well.

Do not commit the Web client secret, a filled-in `env/dart_defines.json`, or `backend/.env`. The iOS client ID is not that secret. It has to be in the app (dart-define and `Info.plist`) or iOS sign-in cannot return to the app.

### Values you supply

| Name | Where it goes |
|---|---|
| Web client ID | `GOOGLE_WEB_CLIENT_ID` in `env/dart_defines.json`. First ID in `SUPABASE_AUTH_EXTERNAL_GOOGLE_CLIENT_ID`. |
| Web client secret | `SUPABASE_AUTH_EXTERNAL_GOOGLE_SECRET` only. Never in the Flutter app. |
| iOS client ID | `GOOGLE_IOS_CLIENT_ID`. `GIDClientID` in `ios/Runner/Info.plist`. Second ID in the Supabase client ID list. |
| Reversed iOS client ID | URL scheme in `ios/Runner/Info.plist`: `com.googleusercontent.apps.<prefix>`, where `<prefix>` is the iOS client ID with `.apps.googleusercontent.com` removed. Replace the `REPLACEWITHIOSCLIENTID` placeholder. |
| Android package | `com.farmmanager.farm_manager` on the Android OAuth client. No manifest change. |
| Android SHA-1 | Debug and release fingerprints on that Android OAuth client. |
| iOS bundle ID | `com.farmmanager.farmManager` on the iOS OAuth client. |
| Supabase callback | Authorized redirect URI on the **Web** client: `https://<project-ref>.supabase.co/auth/v1/callback`. Local CLI: `http://127.0.0.1:54321/auth/v1/callback`. |

`SUPABASE_AUTH_EXTERNAL_GOOGLE_CLIENT_ID` is comma-separated, Web client ID first: `<web-client-id>,<ios-client-id>`. Append the Android client ID too if Google Cloud shows one and sign-in reports an audience mismatch.

### Google Cloud

1. Configure the OAuth consent screen (app name, support email, and the openid / email / profile scopes).
2. Create a **Web application** client. Authorized JavaScript origins: `http://localhost:8080`, `http://127.0.0.1:8080`, and the production origin. Authorized redirect URIs: the Supabase callback URLs in the table above.
3. Create an **Android** client. Package name `com.farmmanager.farm_manager`. Add the SHA-1 of the keystore you actually sign with.
   Debug fingerprint:

   ```bash
   cd android
   ./gradlew signingReport
   ```

   Use the SHA-1 under the `debug` variant for local devices. Add the release keystore SHA-1 before you ship. Google sign-in on Android fails without the matching fingerprint. The manifest does not need a Google intent filter.
4. Create an **iOS** client with bundle ID `com.farmmanager.farmManager`. Copy its client ID into the dart-define, `GIDClientID`, and the reversed URL scheme.

### Supabase

Hosted project: Authentication → Providers → Google. Enable it. Client IDs as above (Web first). Client secret is the Web client secret. Turn **Skip nonce check** on.

Authentication → URL configuration. Site URL is the app origin (`http://localhost:8080` locally). Redirect URLs include that origin, `…/login`, and `…/invite` (query strings included, so `/invite?token=` is allowed).

Local stack, from `backend/` (`.env` is gitignored; start from the example):

```bash
cd backend
cp .env.example .env
# set SUPABASE_AUTH_EXTERNAL_GOOGLE_CLIENT_ID and SUPABASE_AUTH_EXTERNAL_GOOGLE_SECRET
npx supabase start
```

`[auth.external.google]` is enabled in `config.toml`, so `supabase start` expects those two variables. Placeholders let the stack boot; Google sign-in itself fails until they are the real Web client ID (Web first, then iOS) and the Web client secret. After editing `config.toml`, run `npx supabase stop` then `npx supabase start`.

Apply `backend/supabase/migrations/20251204160000_google_profile_metadata.sql` with the other migrations (`supabase db push`, or `supabase db reset` locally). It teaches the profile-on-signup trigger to read Google's `name` / `picture` as well as `full_name` / `avatar_url`.

### Flutter

```bash
cp env/dart_defines.example.json env/dart_defines.json
# set GOOGLE_WEB_CLIENT_ID and GOOGLE_IOS_CLIENT_ID
flutter run -d chrome --web-port=8080 --dart-define-from-file=env/dart_defines.json
```

Leave either client ID empty and the Google button stays off. iOS needs both. Android and web need the Web client ID.

## Deploying web to Coolify

Production site: [https://farmmanager.lourensmarx.co.za](https://farmmanager.lourensmarx.co.za).

In Coolify, create a Dockerfile build-pack application from this repository. The image listens on port **80**. Set the public domain to `farmmanager.lourensmarx.co.za` and the health check path to `/healthz` (plain `200`).

The build stage starts `FROM ghcr.io/cirruslabs/flutter:stable`, then installs Flutter **3.50.1** (Dart 3.14). The GHCR `:stable` tag is still Flutter 3.44 / Dart 3.12, which does not satisfy `sdk: ^3.13.5` in `pubspec.yaml`.

Build args are compiled into the Flutter web bundle (`--dart-define`). Names match `String.fromEnvironment` in `lib/` and `env/dart_defines.example.json`. A new image build is required after any change. The build fails if `SUPABASE_URL` or `SUPABASE_ANON_KEY` is empty. `TASK_PROOFS_BUCKET` defaults to `task-proofs`.

Set `APP_URL` and `INVITE_BASE_URL` to `https://farmmanager.lourensmarx.co.za`. Allow that origin (and `/login`, `/invite`) in Supabase Auth redirect URLs, and add it as an authorized JavaScript origin on the Google Web client.

| Build arg | Required |
|---|---|
| `SUPABASE_URL` | yes |
| `SUPABASE_ANON_KEY` | yes |
| `INVITE_BASE_URL` | no (use the production origin) |
| `APP_URL` | no (use the production origin) |
| `TASK_PROOFS_BUCKET` | no (default `task-proofs`) |
| `GOOGLE_WEB_CLIENT_ID` | no (Google button stays hidden when empty) |
| `GOOGLE_IOS_CLIENT_ID` | no (not used by the web build) |
| `FIREBASE_PROJECT_ID` | no |
| `FIREBASE_API_KEY` | no |
| `FIREBASE_MESSAGING_SENDER_ID` | no |
| `FIREBASE_APP_ID` | no |
| `FIREBASE_ANDROID_APP_ID` | no |
| `FIREBASE_IOS_APP_ID` | no |
| `FIREBASE_WEB_APP_ID` | no |
| `FIREBASE_VAPID_KEY` | no |

Leave the Firebase args empty to ship without push. Do not put the Google web client secret in these args.
