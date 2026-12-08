-- Runs ordered migrations from the mounted /migrations volume (first container boot only).
\ir /migrations/20251031120000_initial_schema.sql
\ir /migrations/20251031120001_rls_policies.sql
\ir /migrations/20251031130000_invite_and_recurrence.sql
\ir /migrations/20251123180000_assignments_tenancy_audit.sql
\ir /migrations/20251204120000_proof_review_and_storage.sql
\ir /migrations/20251204130000_notifications_inbox.sql
\ir /migrations/20251204160000_google_profile_metadata.sql
\ir /migrations/20251207120000_invite_role_and_delivery.sql
\ir /migrations/20251208120000_pending_invitation_for_current_user.sql
