-- In-app notifications, preferences, device tokens, push dispatch, and reminders.
-- read_at and task_id already exist on public.notifications. This adds type and payload,
-- preference and device-token tables, and jobs that call notify_user.

ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS type text NOT NULL DEFAULT 'team_update',
  ADD COLUMN IF NOT EXISTS payload jsonb NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE public.notifications
  DROP CONSTRAINT IF EXISTS notifications_type_check;

ALTER TABLE public.notifications
  ADD CONSTRAINT notifications_type_check CHECK (
    type IN (
      'task_assigned',
      'task_approved',
      'task_rejected',
      'task_due_soon',
      'task_overdue',
      'daily_summary',
      'team_update'
    )
  );

CREATE INDEX IF NOT EXISTS notifications_user_unread_idx
  ON public.notifications (user_id, created_at DESC)
  WHERE read_at IS NULL;

ALTER TABLE public.notifications REPLICA IDENTITY FULL;

-- Realtime: publication exists on Supabase (local and hosted), not on plain Docker Postgres.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'notifications'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
    END IF;
  END IF;
END $$;

-- Clients may only stamp their own rows as read; they cannot reassign them.
DROP POLICY IF EXISTS notifications_update ON public.notifications;
CREATE POLICY notifications_update ON public.notifications
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE TABLE public.notification_preferences (
  user_id uuid PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  task_reminders boolean NOT NULL DEFAULT true,
  team_updates boolean NOT NULL DEFAULT true,
  daily_summary boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER notification_preferences_set_updated_at
  BEFORE UPDATE ON public.notification_preferences
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE ON public.notification_preferences TO authenticated;

CREATE POLICY notification_preferences_select ON public.notification_preferences
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY notification_preferences_insert ON public.notification_preferences
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY notification_preferences_update ON public.notification_preferences
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE TABLE public.device_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  token text NOT NULL UNIQUE,
  platform text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX device_tokens_user_id_idx ON public.device_tokens (user_id);

CREATE TRIGGER device_tokens_set_updated_at
  BEFORE UPDATE ON public.device_tokens
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.device_tokens TO authenticated;

CREATE POLICY device_tokens_select ON public.device_tokens
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY device_tokens_insert ON public.device_tokens
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY device_tokens_update ON public.device_tokens
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY device_tokens_delete ON public.device_tokens
  FOR DELETE TO authenticated
  USING (user_id = auth.uid());

-- Upsert by token. A refreshed token can move to the signed-in user, which a
-- plain RLS update cannot do when the previous row belongs to someone else.
CREATE OR REPLACE FUNCTION public.register_device_token(
  p_token text,
  p_platform text
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;
  IF p_token IS NULL OR length(btrim(p_token)) < 8 THEN
    RAISE EXCEPTION 'token_required';
  END IF;
  IF p_platform IS NULL OR length(btrim(p_platform)) < 1 THEN
    RAISE EXCEPTION 'platform_required';
  END IF;

  INSERT INTO public.device_tokens (user_id, token, platform)
  VALUES (auth.uid(), btrim(p_token), btrim(p_platform))
  ON CONFLICT (token) DO UPDATE
    SET user_id = EXCLUDED.user_id,
        platform = EXCLUDED.platform,
        updated_at = now();
END;
$$;

REVOKE ALL ON FUNCTION public.register_device_token(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.register_device_token(text, text) TO authenticated;

-- Category map shared with the client and the send-push function:
--   task_due_soon, task_overdue -> task_reminders (default on)
--   daily_summary               -> daily_summary (default off)
--   everything else             -> team_updates (default on)
CREATE OR REPLACE FUNCTION public.notification_allowed(
  p_user_id uuid,
  p_type text
) RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT CASE
    WHEN p_type IN ('task_due_soon', 'task_overdue') THEN COALESCE(
      (SELECT np.task_reminders
       FROM public.notification_preferences np
       WHERE np.user_id = p_user_id),
      true
    )
    WHEN p_type = 'daily_summary' THEN COALESCE(
      (SELECT np.daily_summary
       FROM public.notification_preferences np
       WHERE np.user_id = p_user_id),
      false
    )
    ELSE COALESCE(
      (SELECT np.team_updates
       FROM public.notification_preferences np
       WHERE np.user_id = p_user_id),
      true
    )
  END;
$$;

REVOKE ALL ON FUNCTION public.notification_allowed(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.notification_allowed(uuid, text) TO authenticated, service_role;

DROP FUNCTION IF EXISTS public.notify_user(uuid, uuid, uuid, uuid, text, text, text);

CREATE OR REPLACE FUNCTION public.notify_user(
  p_business_id uuid,
  p_user_id uuid,
  p_task_id uuid,
  p_assignment_id uuid,
  p_title text,
  p_body text,
  p_event_key text,
  p_type text DEFAULT 'team_update',
  p_payload jsonb DEFAULT '{}'::jsonb
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_user_id IS NULL OR p_event_key IS NULL OR length(btrim(p_event_key)) = 0 THEN
    RETURN;
  END IF;
  IF NOT public.notification_allowed(p_user_id, COALESCE(NULLIF(btrim(p_type), ''), 'team_update')) THEN
    RETURN;
  END IF;

  INSERT INTO public.notifications (
    business_id, user_id, task_id, assignment_id, title, body, event_key, type, payload
  ) VALUES (
    p_business_id,
    p_user_id,
    p_task_id,
    p_assignment_id,
    p_title,
    p_body,
    p_event_key,
    COALESCE(NULLIF(btrim(p_type), ''), 'team_update'),
    COALESCE(p_payload, '{}'::jsonb)
  )
  ON CONFLICT (event_key) DO NOTHING;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_user(uuid, uuid, uuid, uuid, text, text, text, text, jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.notify_user(uuid, uuid, uuid, uuid, text, text, text, text, jsonb)
  TO authenticated, service_role;

-- Proof review already notifies from task_assignments_guard_status (BEFORE UPDATE).
-- Do not add a second trigger. This replacement only adds type and payload so
-- notify_user can apply notification preferences. One review still inserts one row.
DROP TRIGGER IF EXISTS task_assignments_notify_status ON public.task_assignments;
DROP FUNCTION IF EXISTS public.notify_assignment_status();

CREATE OR REPLACE FUNCTION public.guard_assignment_status()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_business_id uuid;
  v_requires_approval boolean;
  v_task_title text;
  v_is_assignee boolean;
  v_is_manager boolean;
  v_event public.audit_event_type;
  v_notify_title text;
  v_notify_body text;
  v_notify_type text;
BEGIN
  IF NEW.status IS NOT DISTINCT FROM OLD.status THEN
    RETURN NEW;
  END IF;

  SELECT t.business_id, t.requires_approval, t.title
    INTO v_business_id, v_requires_approval, v_task_title
  FROM public.tasks t
  WHERE t.id = NEW.task_id;

  IF v_business_id IS NULL THEN
    RAISE EXCEPTION 'not_authorized';
  END IF;

  -- submitted -> completed|rejected is the manager review decision.
  IF OLD.status = 'submitted'::public.assignment_status
     AND NEW.status IN (
       'completed'::public.assignment_status,
       'rejected'::public.assignment_status
     ) THEN
    IF auth.uid() IS NOT NULL
       AND NOT public.is_manager_or_owner(v_business_id) THEN
      RAISE EXCEPTION 'not_authorized';
    END IF;

    IF NEW.status = 'rejected'::public.assignment_status THEN
      NEW.completed_at := NULL;
      v_event := 'completion_rejected'::public.audit_event_type;
      v_notify_title := 'Proof rejected';
      v_notify_body := CASE
        WHEN NULLIF(trim(COALESCE(NEW.rejection_reason, '')), '') IS NOT NULL
          THEN v_task_title || ': ' || trim(NEW.rejection_reason)
        ELSE v_task_title
      END;
      v_notify_type := 'task_rejected';
    ELSE
      IF NEW.completed_at IS NULL THEN
        NEW.completed_at := now();
      END IF;
      NEW.rejection_reason := NULL;
      v_event := 'completion_approved'::public.audit_event_type;
      v_notify_title := 'Proof approved';
      v_notify_body := v_task_title;
      v_notify_type := 'task_approved';
    END IF;

    PERFORM public.record_audit(
      v_business_id,
      NEW.task_id,
      NEW.id,
      v_event,
      jsonb_build_object('status', OLD.status),
      jsonb_build_object(
        'status', NEW.status,
        'rejection_reason', NEW.rejection_reason
      )
    );

    PERFORM public.notify_user(
      v_business_id,
      NEW.employee_id,
      NEW.task_id,
      NEW.id,
      v_notify_title,
      v_notify_body,
      'assignment-review-' || NEW.id::text || '-' || NEW.status::text
        || '-' || clock_timestamp()::text,
      v_notify_type,
      jsonb_build_object(
        'title', v_task_title,
        'status', NEW.status,
        'rejection_reason', NEW.rejection_reason
      )
    );

    RETURN NEW;
  END IF;

  -- SQL admin and the service role have no end-user JWT.
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  v_is_assignee := NEW.employee_id = auth.uid();
  v_is_manager := public.is_manager_or_owner(v_business_id);

  IF NOT v_is_assignee AND NOT v_is_manager THEN
    RAISE EXCEPTION 'not_authorized';
  END IF;

  IF NEW.status = 'completed'::public.assignment_status AND v_requires_approval THEN
    RAISE EXCEPTION 'approval_required';
  END IF;

  IF NEW.status = 'rejected'::public.assignment_status AND NOT v_is_manager THEN
    RAISE EXCEPTION 'not_authorized';
  END IF;

  -- Resubmit after a rejection starts a clean review.
  IF NEW.status = 'submitted'::public.assignment_status
     AND OLD.status = 'rejected'::public.assignment_status THEN
    NEW.rejection_reason := NULL;
    NEW.completed_at := NULL;
  END IF;

  RETURN NEW;
END;
$$;

-- Due soon (next 24h) and overdue for incomplete assignments, plus a daily
-- summary for anyone who opted in. Managers/owners get workspace counts.
-- Employees get their own counts. event_key stops the hourly job from duplicating.
CREATE OR REPLACE FUNCTION public.enqueue_task_reminders(
  p_now timestamptz DEFAULT now()
) RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_before integer;
  v_after integer;
  v_day text;
  v_day_start timestamptz;
  r record;
  v_subject uuid;
  v_due_today bigint;
  v_overdue bigint;
  v_body text;
BEGIN
  SELECT count(*) INTO v_before FROM public.notifications;
  v_day := to_char(p_now AT TIME ZONE 'UTC', 'YYYY-MM-DD');
  v_day_start := date_trunc('day', p_now AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';

  FOR r IN
    SELECT *
    FROM (
      SELECT
        a.id AS assignment_id,
        a.employee_id,
        t.id AS task_id,
        t.business_id,
        t.title,
        t.due_date
      FROM public.task_assignments a
      JOIN public.tasks t ON t.id = a.task_id
      WHERE a.status IN ('pending', 'in_progress', 'rejected')
        AND t.cancelled_at IS NULL
        AND t.due_date IS NOT NULL
        AND EXISTS (
          SELECT 1
          FROM public.business_memberships bm
          WHERE bm.business_id = t.business_id
            AND bm.user_id = a.employee_id
            AND bm.status = 'active'::public.membership_status
            AND bm.deactivated_at IS NULL
        )
      UNION ALL
      SELECT
        NULL::uuid AS assignment_id,
        t.assignee_id AS employee_id,
        t.id AS task_id,
        t.business_id,
        t.title,
        t.due_date
      FROM public.tasks t
      WHERE t.assignee_id IS NOT NULL
        AND t.cancelled_at IS NULL
        AND t.due_date IS NOT NULL
        AND NOT EXISTS (
          SELECT 1 FROM public.task_assignments a WHERE a.task_id = t.id
        )
        AND EXISTS (
          SELECT 1
          FROM public.business_memberships bm
          WHERE bm.business_id = t.business_id
            AND bm.user_id = t.assignee_id
            AND bm.status = 'active'::public.membership_status
            AND bm.deactivated_at IS NULL
        )
    ) work
  LOOP
    v_subject := COALESCE(r.assignment_id, r.task_id);
    IF r.due_date > p_now AND r.due_date <= p_now + interval '24 hours' THEN
      PERFORM public.notify_user(
        r.business_id,
        r.employee_id,
        r.task_id,
        r.assignment_id,
        'Task due soon',
        r.title,
        'task-due-soon:' || v_subject::text || ':' || r.employee_id::text || ':' ||
          to_char(r.due_date AT TIME ZONE 'UTC', 'YYYY-MM-DD'),
        'task_due_soon',
        jsonb_build_object('title', r.title, 'due_date', r.due_date)
      );
    ELSIF r.due_date <= p_now THEN
      PERFORM public.notify_user(
        r.business_id,
        r.employee_id,
        r.task_id,
        r.assignment_id,
        'Task overdue',
        r.title,
        'task-overdue:' || v_subject::text || ':' || r.employee_id::text || ':' || v_day,
        'task_overdue',
        jsonb_build_object('title', r.title, 'due_date', r.due_date)
      );
    END IF;
  END LOOP;

  FOR r IN
    SELECT bm.user_id, bm.business_id, bm.role, b.name AS business_name
    FROM public.business_memberships bm
    JOIN public.businesses b ON b.id = bm.business_id
    JOIN public.notification_preferences p
      ON p.user_id = bm.user_id
     AND p.daily_summary
    WHERE bm.status = 'active'::public.membership_status
      AND bm.deactivated_at IS NULL
  LOOP
    -- Managers see the whole workspace. Employees see work assigned to them.
    -- "Due today" is still ahead of p_now; overdue is already due. The two do not overlap.
    IF r.role IN ('owner'::public.membership_role, 'manager'::public.membership_role) THEN
      SELECT
        count(DISTINCT t.id) FILTER (
          WHERE t.due_date > p_now AND t.due_date < v_day_start + interval '1 day'
        ),
        count(DISTINCT t.id) FILTER (
          WHERE t.due_date <= p_now
        )
      INTO v_due_today, v_overdue
      FROM public.tasks t
      WHERE t.business_id = r.business_id
        AND t.cancelled_at IS NULL
        AND t.due_date IS NOT NULL
        AND (
          EXISTS (
            SELECT 1
            FROM public.task_assignments a
            WHERE a.task_id = t.id
              AND a.status IN ('pending', 'in_progress', 'rejected')
          )
          OR (
            t.assignee_id IS NOT NULL
            AND NOT EXISTS (
              SELECT 1 FROM public.task_assignments a WHERE a.task_id = t.id
            )
          )
        );

      v_body := r.business_name || ': ' || v_due_today || ' due today, ' ||
        v_overdue || ' overdue.';
    ELSE
      SELECT
        count(DISTINCT t.id) FILTER (
          WHERE t.due_date > p_now AND t.due_date < v_day_start + interval '1 day'
        ),
        count(DISTINCT t.id) FILTER (
          WHERE t.due_date <= p_now
        )
      INTO v_due_today, v_overdue
      FROM public.tasks t
      WHERE t.business_id = r.business_id
        AND t.cancelled_at IS NULL
        AND t.due_date IS NOT NULL
        AND (
          EXISTS (
            SELECT 1
            FROM public.task_assignments a
            WHERE a.task_id = t.id
              AND a.employee_id = r.user_id
              AND a.status IN ('pending', 'in_progress', 'rejected')
          )
          OR (
            t.assignee_id = r.user_id
            AND NOT EXISTS (
              SELECT 1 FROM public.task_assignments a WHERE a.task_id = t.id
            )
          )
        );

      v_body := v_due_today || ' due today, ' || v_overdue || ' overdue.';
    END IF;

    IF v_due_today + v_overdue = 0 THEN
      CONTINUE;
    END IF;

    PERFORM public.notify_user(
      r.business_id,
      r.user_id,
      NULL,
      NULL,
      'Daily summary',
      v_body,
      'daily-summary:' || r.user_id::text || ':' || v_day,
      'daily_summary',
      jsonb_build_object(
        'due_today', v_due_today,
        'overdue', v_overdue,
        'business_name', r.business_name
      )
    );
  END LOOP;

  SELECT count(*) INTO v_after FROM public.notifications;
  RETURN v_after - v_before;
END;
$$;

REVOKE ALL ON FUNCTION public.enqueue_task_reminders(timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.enqueue_task_reminders(timestamptz) TO service_role;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'supabase_admin') THEN
    GRANT EXECUTE ON FUNCTION public.enqueue_task_reminders(timestamptz) TO supabase_admin;
  END IF;
END $$;

-- Hourly. pg_cron is not installed on plain Docker Postgres and must be enabled
-- on hosted Supabase before this schedule is created. Re-run the snippet in
-- backend/README.md if this migration applied before the extension existed.
DO $schedule$
BEGIN
  CREATE EXTENSION IF NOT EXISTS pg_cron;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'pg_cron is not available (%). Enable it, then schedule farm-task-reminders.', SQLERRM;
END
$schedule$;

DO $schedule$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'farm-task-reminders') THEN
      PERFORM cron.unschedule('farm-task-reminders');
    END IF;
    PERFORM cron.schedule(
      'farm-task-reminders',
      '15 * * * *',
      'SELECT public.enqueue_task_reminders();'
    );
  END IF;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'pg_cron schedule skipped: %', SQLERRM;
END
$schedule$;

-- Optional pg_net fan-out. Leave the settings empty and use a Dashboard database
-- webhook instead when you do not want the URL stored in the database.
-- Use one path only, or each insert will send two pushes.
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'postgres') THEN
    GRANT USAGE ON SCHEMA private TO postgres;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN
    GRANT USAGE ON SCHEMA private TO service_role;
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS private.integration_settings (
  key text PRIMARY KEY,
  value text NOT NULL
);

REVOKE ALL ON private.integration_settings FROM PUBLIC;

CREATE OR REPLACE FUNCTION private.dispatch_notification_push()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
DECLARE
  v_url text;
  v_secret text;
BEGIN
  SELECT value INTO v_url
  FROM private.integration_settings
  WHERE key = 'push_webhook_url';

  IF v_url IS NULL OR btrim(v_url) = '' THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_net') THEN
    RAISE WARNING 'push webhook URL is set but pg_net is not installed';
    RETURN NEW;
  END IF;

  SELECT value INTO v_secret
  FROM private.integration_settings
  WHERE key = 'push_webhook_secret';

  PERFORM net.http_post(
    url := btrim(v_url),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-webhook-secret', COALESCE(v_secret, '')
    ),
    body := jsonb_build_object(
      'type', 'INSERT',
      'table', 'notifications',
      'schema', 'public',
      'record', to_jsonb(NEW)
    )
  );

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'dispatch_notification_push: %', SQLERRM;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.dispatch_notification_push() FROM PUBLIC;

DROP TRIGGER IF EXISTS notifications_dispatch_push ON public.notifications;
CREATE TRIGGER notifications_dispatch_push
  AFTER INSERT ON public.notifications
  FOR EACH ROW EXECUTE FUNCTION private.dispatch_notification_push();
