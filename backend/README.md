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

Auth redirects allow `http://localhost:8080`. The login email template (6-digit code + magic link) is `supabase/templates/magic_link.html`. The `task-proofs` storage bucket is created by `config.toml`.

After editing `config.toml`, run `npx supabase stop` then `npx supabase start`.

Link and push to a remote project:

```bash
supabase link --project-ref <your-project-ref>
supabase db push
```

Create the storage bucket in the Supabase dashboard (or CLI): **`task-proofs`** (public or signed URLs per your policy).

## Migration order

1. `20251031120000_initial_schema.sql` — tables, enums, indexes, profile-on-signup trigger  
2. `20251031120001_rls_policies.sql` — helper functions, RLS, `get_invitation_by_token`  
3. `20251031130000_invite_and_recurrence.sql` — `accept_invitation`, `recurrence_parent_id`  

See [supabase/README.md](./supabase/README.md) for RLS overview.

## Multi-tenancy model

- Tenant boundary: `is_active_member(business_id)`  
- Managers/owners: invitations, tasks, memberships  
- Employees: read tenant data; complete assigned tasks with proof payloads  
- Invites: pre-auth preview via `get_invitation_by_token(token)`; accept via `accept_invitation(token)` after sign-in  

Never ship the **service role** key in the Flutter app.
