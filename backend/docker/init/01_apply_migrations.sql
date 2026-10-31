-- Runs ordered migrations from the mounted /migrations volume (first container boot only).
\ir /migrations/20251031120000_initial_schema.sql
\ir /migrations/20251031120001_rls_policies.sql
\ir /migrations/20251031130000_invite_and_recurrence.sql
