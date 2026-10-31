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

## Run the app

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # Isar codegen if needed

flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY \
  --dart-define=INVITE_BASE_URL=https://farmmanager.app
```

Deep links: configure `/invite?token=...` on your domain or custom scheme to match `go_router` (`AppRouter.invitePath`).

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
