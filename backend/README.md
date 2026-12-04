# Farm Manager — Backend

PostgreSQL schema, Row Level Security (RLS), and RPCs for the offline-first Flutter client.

The mobile app lives at the **repository root** (`lib/`, `pubspec.yaml`). This folder is the database and Supabase migration source of truth.

## Layout

```
backend/
  docker-compose.yml          # Local PostgreSQL
  docker/init/                # Auth stub + migration runner (first boot)
  supabase/migrations/        # Ordered SQL migrations + RLS
```

## Option A — Docker PostgreSQL (schema only)

Applies all migrations on first container start. Use this for schema review, SQL tooling, or integration tests. **Auth, Storage, and OTP** still require Supabase (Option B or hosted).

```bash
cd backend
cp .env.example .env   # optional overrides
docker compose up -d
docker compose logs -f postgres
```

Connection string:

```
postgresql://farm:farm_dev@localhost:5432/farm_manager
```

Reset data:

```bash
docker compose down -v
docker compose up -d
```

## Option B — Full local Supabase stack

From the repository root (Docker must be running):

```powershell
..\scripts\start-local.ps1
```

Or from `backend/`:

```bash
npx supabase start
npx supabase status
```

Auth redirects allow `http://localhost:8080`. The login email template (6-digit code + magic link) is `supabase/templates/magic_link.html`. The `task-proofs` storage bucket is private (`config.toml` and the storage migration both set `public = false`).

After editing `config.toml`, run `npx supabase stop` then `npx supabase start`.

Link and push to a remote project (applies any migrations not yet on the remote, including proof-review storage policies and `review_assignment`):

```bash
supabase link --project-ref <your-project-ref>
supabase db push
```

`task-proofs` stays private. Clients store an object path and download with a signed URL. Members of the task's business can read. The assigned employee uploads under `{business_id}/{task_id}/{employee_id}/{photo|signature}/{file}`.

## Migration order

1. `20251031120000_initial_schema.sql` — tables, enums, indexes, profile-on-signup trigger  
2. `20251031120001_rls_policies.sql` — helper functions, RLS, `get_invitation_by_token`  
3. `20251031130000_invite_and_recurrence.sql` — `accept_invitation`, `recurrence_parent_id`  
4. `20251123180000_assignments_tenancy_audit.sql` — multi-assignee tasks, approval flag, audit, notifications, private `task-proofs` bucket  
5. `20251204120000_proof_review_and_storage.sql` — `storage.objects` RLS, `review_assignment`, review trigger (audit + `notify_user`)  
6. `20251204130000_notifications_inbox.sql` — inbox columns, preferences, device tokens, reminders, push trigger  
7. `20251204160000_google_profile_metadata.sql` — profile name and photo from Google metadata (`name` / `picture` as well as `full_name` / `avatar_url`)  

See [supabase/README.md](./supabase/README.md) for RLS overview.

## Proof review

- Employees submit proof on their assignment. If `tasks.requires_approval` is true, the assignment moves to `submitted`. Otherwise it moves to `completed`.
- Owners and managers call `review_assignment(assignment_id, 'completed' | 'rejected', reason)`. The reason is optional in SQL. Rejection stores `task_assignments.rejection_reason` (column added with assignments).
- `task_assignments_guard_status` is the only approve/reject notifier. It writes `audit_events` (`completion_approved` or `completion_rejected`) and calls `notify_user` once for the employee. The inbox migration teaches that call to set `type` and `payload` and to honor notification preferences.
- Employees move a `rejected` assignment back to `submitted` by submitting again. The previous reason is cleared.

## Notifications

`notify_user` writes one inbox row per `event_key` and drops it when the recipient's preference is off:

| `type` | Preference (default) |
|---|---|
| `task_due_soon`, `task_overdue` | Task reminders (on) |
| `task_assigned`, `task_approved`, `task_rejected`, `team_update` | Team updates (on) |
| `daily_summary` | Daily summary (off) |

Creating a task still notifies each assignee from the client. Approve and reject stay on the proof-review trigger above.

`enqueue_task_reminders()` inserts due-soon (next 24 hours) and overdue rows for incomplete assignments, plus a daily summary for members who turned that toggle on. Managers and owners get workspace counts. Other members get their own counts. Event keys stop the hourly job from inserting duplicates. Seed tasks include assignment rows, so the seeded workspace is enough to try this.

The SQL test rolls back its fixtures:

```bash
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/notifications_reminders_test.sql
```

### Reminders on hosted Supabase

`pg_cron` is not on by default. In the dashboard open **Database → Extensions**, enable `pg_cron`, then run this in the SQL editor if the migration applied before the extension existed:

```sql
CREATE EXTENSION IF NOT EXISTS pg_cron;

SELECT cron.unschedule(jobid)
FROM cron.job
WHERE jobname = 'farm-task-reminders';

SELECT cron.schedule(
  'farm-task-reminders',
  '15 * * * *',
  $$SELECT public.enqueue_task_reminders();$$
);
```

That runs at minute 15 of every hour, in the database timezone (UTC on hosted Supabase). Confirm with `SELECT * FROM cron.job;`. Plain Docker Postgres does not ship `pg_cron`; call `SELECT public.enqueue_task_reminders();` by hand there.

To try it against the seed workspace after `supabase db reset`, run the function once in the SQL editor and sign in as an employee. Passwords for the seed users are in `supabase/seed.sql`.

### Push (FCM HTTP v1)

The Edge Function is `supabase/functions/send-push`. It reads `FCM_SERVICE_ACCOUNT` (the Firebase service account JSON) and `PUSH_WEBHOOK_SECRET`. If either secret is missing it returns 200 and sends nothing, so the inbox still works before Firebase is ready.

```bash
cd backend
supabase secrets set FCM_SERVICE_ACCOUNT="$(cat /path/to/service-account.json)"
supabase secrets set PUSH_WEBHOOK_SECRET="$(openssl rand -hex 32)"
supabase functions deploy send-push --no-verify-jwt
```

Create the service account in Google Cloud with the **Firebase Cloud Messaging API** enabled, and grant it **Firebase Cloud Messaging API Admin** (or a role that can call `messages:send`). Do not commit the JSON.

Trigger it on insert. Use one of these, not both:

1. **Dashboard webhook (hosted).** Database → Webhooks → Create. Table `public.notifications`, event INSERT, type Supabase Edge Function, function `send-push`. Add header `x-webhook-secret` with the same value as `PUSH_WEBHOOK_SECRET`.
2. **pg_net trigger (local or self-hosted).** Enable the `pg_net` extension, then store the function URL. The migration's trigger posts the new row when these settings exist:

```sql
CREATE EXTENSION IF NOT EXISTS pg_net;

INSERT INTO private.integration_settings (key, value)
VALUES
  ('push_webhook_url', 'https://<project-ref>.supabase.co/functions/v1/send-push'),
  ('push_webhook_secret', '<same value as PUSH_WEBHOOK_SECRET>')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
```

Locally the URL is `http://127.0.0.1:54321/functions/v1/send-push` while `supabase functions serve send-push` is running. `private.integration_settings` is not exposed through the Data API.

Invalid FCM tokens (`UNREGISTERED` / `NOT_FOUND`) are deleted from `device_tokens`.

### Client Firebase setup

The Flutter app reads compile-time defines and does not ship a Firebase project. Leave them empty to run without push. Android package `com.farmmanager.farm_manager`. iOS bundle `com.farmmanager.farmManager`.

1. Create a Firebase project and add Android, iOS, and Web apps.
2. Put `google-services.json` in `android/app/` and `GoogleService-Info.plist` in `ios/Runner/` (both gitignored). Add the plist to the Runner target in Xcode. The Google Services Gradle plugin turns on only when the json file is present, and `FirebaseInitProvider` is removed so Android still launches without it.
3. Copy the web app config into `web/firebase-messaging-sw.js` for background web push. An empty file is a no-op.
4. Add the defines to `env/dart_defines.json` (see `env/dart_defines.example.json`): `FIREBASE_PROJECT_ID`, `FIREBASE_API_KEY`, `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_APP_ID`. Per-platform app ids (`FIREBASE_ANDROID_APP_ID`, `FIREBASE_IOS_APP_ID`, `FIREBASE_WEB_APP_ID`) override `FIREBASE_APP_ID` when set. Web token registration also needs `FIREBASE_VAPID_KEY` from Cloud Messaging → Web Push certificates.
5. `flutterfire configure` may write `lib/firebase_options.dart`. That file is gitignored. This app does not import it; the dart-defines above are the source of truth.

On launch the app requests notification permission, upserts the FCM token through `register_device_token`, refreshes it when Firebase rotates the token, and deletes the row on sign-out. Foreground messages show a snackbar. Tapping a notification opens `/tasks/<task id>` when the payload includes `task_id`.

## Multi-tenancy model

- Tenant boundary: `is_active_member(business_id)`  
- Managers/owners: invitations, tasks, memberships  
- Employees: read tenant data; complete assigned tasks with proof payloads  
- Invites: pre-auth preview via `get_invitation_by_token(token)`; accept via `accept_invitation(token)` after sign-in  

Never ship the **service role** key in the Flutter app.

## Google sign-in

`config.toml` enables `[auth.external.google]`. The client ID and secret are read from the environment (`SUPABASE_AUTH_EXTERNAL_GOOGLE_CLIENT_ID`, `SUPABASE_AUTH_EXTERNAL_GOOGLE_SECRET` in `backend/.env`). See the root [README](../README.md) for the Google Cloud clients, the SHA-1 fingerprint, the iOS URL scheme, and the hosted dashboard settings. Do not commit the client secret.

`skip_nonce_check` is true so native iOS ID tokens are accepted. Redirect allow-list entries include `/login` and `/invite`.

`20251204160000_google_profile_metadata.sql` updates `handle_new_user` so a Google account's name and photo are stored. Web OAuth metadata uses `full_name` and `avatar_url`. Native ID tokens use `name` and `picture`. Docker init applies it after `20251204130000_notifications_inbox.sql`.
