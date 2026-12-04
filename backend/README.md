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

See [supabase/README.md](./supabase/README.md) for RLS overview.

## Proof review

- Employees submit proof on their assignment. If `tasks.requires_approval` is true, the assignment moves to `submitted`. Otherwise it moves to `completed`.
- Owners and managers call `review_assignment(assignment_id, 'completed' | 'rejected', reason)`. The reason is optional in SQL. Rejection stores `task_assignments.rejection_reason` (column added with assignments).
- The status trigger writes `audit_events` (`completion_approved` or `completion_rejected`) and calls `notify_user` for the employee.
- Employees move a `rejected` assignment back to `submitted` by submitting again. The previous reason is cleared.

## Multi-tenancy model

- Tenant boundary: `is_active_member(business_id)`  
- Managers/owners: invitations, tasks, memberships  
- Employees: read tenant data; complete assigned tasks with proof payloads  
- Invites: pre-auth preview via `get_invitation_by_token(token)`; accept via `accept_invitation(token)` after sign-in  

Never ship the **service role** key in the Flutter app.
