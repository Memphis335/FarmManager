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
    Auth[Auth OTP / Magic link]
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

`flutter_bloc`, `go_router`, `supabase_flutter`, `isar`, `connectivity_plus`, `image_picker`, `hand_signature`, `geolocator`
