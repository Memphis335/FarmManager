# Supabase migrations (Farm Manager)

PostgreSQL schema and Row Level Security for multi-tenant businesses, tasks, and invitations.

## Prerequisites

- [Supabase CLI](https://supabase.com/docs/guides/cli) installed
- Docker (for local `supabase start`) or a linked remote project

## Apply locally

From the `backend/` directory:

```bash
cd backend
supabase init   # only if supabase/config.toml does not exist yet
supabase start  # local Postgres + Auth
supabase db reset   # applies all files in supabase/migrations/
```

For **Postgres-only** local schema (no Auth), use `docker compose up` — see [../README.md](../README.md).

To push to a linked remote project without resetting:

```bash
supabase link --project-ref <your-project-ref>
supabase db push
```

## Migration order

1. `20251031120000_initial_schema.sql` — tables, enums, indexes, `updated_at` triggers, profile-on-signup trigger  
2. `20251031120001_rls_policies.sql` — helper functions, RLS policies, `get_invitation_by_token` RPC  
3. `20251031130000_invite_and_recurrence.sql` — `accept_invitation` RPC, `tasks.recurrence_parent_id`  
4. `20251123180000_assignments_tenancy_audit.sql` — assignments, audit, notifications, private `task-proofs` bucket  
5. `20251204120000_proof_review_and_storage.sql` — `storage.objects` policies, `review_assignment` RPC, review status guard  
6. `20251204130000_notifications_inbox.sql` — preferences, device tokens, reminders, realtime  
7. `20251204160000_google_profile_metadata.sql` — Google name and photo on the profile-on-signup trigger  
8. `20251207120000_invite_role_and_delivery.sql` — `accept_invitation` keeps the invited role; `get_invitation_for_delivery` for send-invite  
9. `20251208120000_pending_invitation_for_current_user.sql` — `get_pending_invitation_for_current_user` matches the signed-in email to a pending invite  

`supabase db push` from `backend/` applies migrations that are not on the linked remote yet. Push, pg_cron, and the webhook are documented in [../README.md](../README.md).

## RLS overview

- **Tenant boundary:** `is_active_member(business_id)` gates reads on businesses, memberships, invitations, tasks, and completions.  
- **Writes:** owners/managers (`is_manager_or_owner`) manage memberships, invitations, and tasks; business row updates/deletes require `owner_id`.  
- **Employees:** read tenant data; insert task completions when assigned (or managers for any member). They can move their own assignment to `submitted`, or to `completed` when the task does not require approval. They cannot approve or reject.  
- **Review:** `review_assignment` lets owners and managers move `submitted` to `completed` or `rejected`. The trigger records `audit_events` and notifies the employee.  
- **Proof files:** `task-proofs` is private. Active members of the task's business can read objects whose path starts with `{business_id}/{task_id}/`. The assigned employee can upload `{business_id}/{task_id}/{employee_id}/{photo|signature}/{file}`.  
- **Invites:** managers and owners insert invitation rows. Any active member can select them, so send-invite uses `get_invitation_for_delivery` (active manager or owner only). Pre-auth preview uses `get_invitation_by_token(token)`. `accept_invitation` stores `invitations.role` on the membership. `get_pending_invitation_for_current_user` returns the newest pending token for the signed-in email. Email delivery is the `send-invite` Edge Function; see [../README.md](../README.md).  
- **Profiles:** users read/update self; read teammates who share an active membership.  
- **Notifications:** users select and update only their own rows. Inserts go through `notify_user`.  
- **Preferences and device tokens:** users read and write only their own rows. `register_device_token` upserts a token onto the signed-in user.

Use the **service role** key only on trusted servers for admin flows (e.g. bulk invite cleanup), never in the Flutter client.
