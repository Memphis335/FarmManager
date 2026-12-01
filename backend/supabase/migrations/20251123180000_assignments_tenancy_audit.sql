-- Multi-assignee tasks, one membership per user, approval, audit, notifications.
-- Keep tasks.assignee_id populated with the first assignee for older clients.

ALTER TABLE public.businesses
  ADD COLUMN IF NOT EXISTS logo_url text;

ALTER TABLE public.business_memberships
  ADD COLUMN IF NOT EXISTS deactivated_at timestamptz;

CREATE UNIQUE INDEX IF NOT EXISTS business_memberships_one_user_idx
  ON public.business_memberships (user_id);

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS start_at timestamptz,
  ADD COLUMN IF NOT EXISTS requires_approval boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS cancelled_at timestamptz;

CREATE TYPE public.assignment_status AS ENUM (
  'pending',
  'in_progress',
  'submitted',
  'completed',
  'rejected',
  'cancelled'
);

CREATE TYPE public.audit_event_type AS ENUM (
  'task_created',
  'task_updated',
  'task_cancelled',
  'assignment_added',
  'assignment_removed',
  'assignment_reassigned',
  'deadline_changed',
  'priority_changed',
  'status_changed',
  'completion_submitted',
  'evidence_submitted',
  'completion_approved',
  'completion_rejected'
);

CREATE TABLE public.task_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id uuid NOT NULL REFERENCES public.tasks (id) ON DELETE CASCADE,
  employee_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE RESTRICT,
  status public.assignment_status NOT NULL DEFAULT 'pending',
  assigned_at timestamptz NOT NULL DEFAULT now(),
  started_at timestamptz,
  completed_at timestamptz,
  notes text,
  rejection_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (task_id, employee_id)
);

CREATE INDEX task_assignments_task_id_idx ON public.task_assignments (task_id);
CREATE INDEX task_assignments_employee_id_idx ON public.task_assignments (employee_id);
CREATE INDEX task_assignments_status_idx ON public.task_assignments (status);

CREATE TRIGGER task_assignments_set_updated_at
  BEFORE UPDATE ON public.task_assignments
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.task_completions
  ADD COLUMN IF NOT EXISTS assignment_id uuid REFERENCES public.task_assignments (id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS notes text;

CREATE INDEX IF NOT EXISTS task_completions_assignment_id_idx
  ON public.task_completions (assignment_id);

CREATE TABLE public.audit_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES public.businesses (id) ON DELETE CASCADE,
  task_id uuid REFERENCES public.tasks (id) ON DELETE CASCADE,
  assignment_id uuid REFERENCES public.task_assignments (id) ON DELETE SET NULL,
  actor_id uuid REFERENCES auth.users (id) ON DELETE SET NULL,
  event_type public.audit_event_type NOT NULL,
  previous_value jsonb,
  new_value jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX audit_events_business_id_idx ON public.audit_events (business_id, created_at DESC);
CREATE INDEX audit_events_task_id_idx ON public.audit_events (task_id, created_at DESC);

CREATE TABLE public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES public.businesses (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  task_id uuid REFERENCES public.tasks (id) ON DELETE CASCADE,
  assignment_id uuid REFERENCES public.task_assignments (id) ON DELETE SET NULL,
  title text NOT NULL,
  body text,
  event_key text NOT NULL,
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (event_key)
);

CREATE INDEX notifications_user_id_idx ON public.notifications (user_id, created_at DESC);

-- Backfill assignments from the legacy single assignee column.
INSERT INTO public.task_assignments (task_id, employee_id, status)
SELECT t.id, t.assignee_id, 'pending'::public.assignment_status
FROM public.tasks t
WHERE t.assignee_id IS NOT NULL
ON CONFLICT (task_id, employee_id) DO NOTHING;

UPDATE public.task_completions c
SET assignment_id = a.id
FROM public.task_assignments a
WHERE c.assignment_id IS NULL
  AND a.task_id = c.task_id
  AND a.employee_id = c.completed_by;

-- One membership per user: accept_invitation refuses a second business.
CREATE OR REPLACE FUNCTION public.accept_invitation(p_token text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_inv public.invitations%ROWTYPE;
  v_membership_id uuid;
  v_existing uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;

  SELECT * INTO v_inv
  FROM public.invitations
  WHERE token = p_token
    AND status = 'pending'::public.invitation_status
    AND expires_at > now()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'invalid_or_expired_invitation';
  END IF;

  SELECT id INTO v_existing
  FROM public.business_memberships
  WHERE user_id = auth.uid()
    AND business_id <> v_inv.business_id
    AND deactivated_at IS NULL
  LIMIT 1;

  IF v_existing IS NOT NULL THEN
    RAISE EXCEPTION 'already_member_of_another_business';
  END IF;

  INSERT INTO public.business_memberships (business_id, user_id, role, status)
  VALUES (
    v_inv.business_id,
    auth.uid(),
    CASE
      WHEN v_inv.role IN ('owner'::public.membership_role, 'manager'::public.membership_role)
        THEN 'employee'::public.membership_role
      ELSE v_inv.role
    END,
    'active'::public.membership_status
  )
  ON CONFLICT (business_id, user_id) DO UPDATE
    SET role = EXCLUDED.role,
        status = 'active'::public.membership_status,
        deactivated_at = NULL,
        updated_at = now()
  RETURNING id INTO v_membership_id;

  UPDATE public.invitations
  SET status = 'accepted'::public.invitation_status,
      updated_at = now()
  WHERE id = v_inv.id;

  RETURN v_membership_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.create_business(p_name text, p_logo_url text DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;
  IF p_name IS NULL OR length(trim(p_name)) < 1 THEN
    RAISE EXCEPTION 'business_name_required';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.business_memberships WHERE user_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'already_member_of_a_business';
  END IF;

  INSERT INTO public.businesses (name, owner_id, logo_url)
  VALUES (trim(p_name), auth.uid(), p_logo_url)
  RETURNING id INTO v_id;

  INSERT INTO public.business_memberships (business_id, user_id, role, status)
  VALUES (v_id, auth.uid(), 'owner'::public.membership_role, 'active'::public.membership_status);

  UPDATE public.users_profiles
  SET role = 'owner'::public.profile_role
  WHERE id = auth.uid();

  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.create_business(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_business(text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.record_audit(
  p_business_id uuid,
  p_task_id uuid,
  p_assignment_id uuid,
  p_event public.audit_event_type,
  p_previous jsonb DEFAULT NULL,
  p_new jsonb DEFAULT NULL
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.audit_events (
    business_id, task_id, assignment_id, actor_id, event_type, previous_value, new_value
  ) VALUES (
    p_business_id, p_task_id, p_assignment_id, auth.uid(), p_event, p_previous, p_new
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.notify_user(
  p_business_id uuid,
  p_user_id uuid,
  p_task_id uuid,
  p_assignment_id uuid,
  p_title text,
  p_body text,
  p_event_key text
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.notifications (
    business_id, user_id, task_id, assignment_id, title, body, event_key
  ) VALUES (
    p_business_id, p_user_id, p_task_id, p_assignment_id, p_title, p_body, p_event_key
  )
  ON CONFLICT (event_key) DO NOTHING;
END;
$$;

-- Recurrence instances + assignment copies. Managers and owners only.
CREATE OR REPLACE FUNCTION public.materialize_due_recurrences(p_business_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count integer := 0;
BEGIN
  IF NOT public.is_manager_or_owner(p_business_id)
     AND NOT public.is_active_member(p_business_id) THEN
    RAISE EXCEPTION 'not_authorized';
  END IF;
  -- Client still generates instance rows; this RPC is a no-op placeholder
  -- so employees do not need INSERT on tasks. Flutter inserts via manager path.
  RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.materialize_due_recurrences(uuid) TO authenticated;

ALTER TABLE public.task_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.task_assignments TO authenticated;
GRANT SELECT, INSERT ON public.audit_events TO authenticated;
GRANT SELECT, UPDATE ON public.notifications TO authenticated;

CREATE POLICY task_assignments_select ON public.task_assignments
  FOR SELECT TO authenticated
  USING (
    public.is_active_member((SELECT t.business_id FROM public.tasks t WHERE t.id = task_id))
  );

CREATE POLICY task_assignments_insert ON public.task_assignments
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_manager_or_owner((SELECT t.business_id FROM public.tasks t WHERE t.id = task_id))
  );

CREATE POLICY task_assignments_update ON public.task_assignments
  FOR UPDATE TO authenticated
  USING (
    employee_id = auth.uid()
    OR public.is_manager_or_owner((SELECT t.business_id FROM public.tasks t WHERE t.id = task_id))
  );

CREATE POLICY task_assignments_delete ON public.task_assignments
  FOR DELETE TO authenticated
  USING (
    public.is_manager_or_owner((SELECT t.business_id FROM public.tasks t WHERE t.id = task_id))
  );

CREATE POLICY audit_events_select ON public.audit_events
  FOR SELECT TO authenticated
  USING (public.is_manager_or_owner(business_id));

CREATE POLICY audit_events_insert ON public.audit_events
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_active_member(business_id) AND actor_id = auth.uid()
  );

CREATE POLICY notifications_select ON public.notifications
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY notifications_update ON public.notifications
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid());

-- Employees may complete only their assignment. Managers still can.
DROP POLICY IF EXISTS task_completions_insert ON public.task_completions;
CREATE POLICY task_completions_insert ON public.task_completions
  FOR INSERT TO authenticated
  WITH CHECK (
    completed_by = auth.uid()
    AND public.is_active_member(
      (SELECT t.business_id FROM public.tasks t WHERE t.id = task_id)
    )
    AND (
      public.is_manager_or_owner(
        (SELECT t.business_id FROM public.tasks t WHERE t.id = task_id)
      )
      OR EXISTS (
        SELECT 1 FROM public.task_assignments a
        WHERE a.task_id = task_completions.task_id
          AND a.employee_id = auth.uid()
          AND (assignment_id IS NULL OR a.id = assignment_id)
      )
      OR EXISTS (
        SELECT 1 FROM public.tasks t
        WHERE t.id = task_id AND t.assignee_id = auth.uid()
      )
    )
  );

-- Active members only (deactivated_at null).
CREATE OR REPLACE FUNCTION public.is_active_member(p_business_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.business_memberships bm
    WHERE bm.business_id = p_business_id
      AND bm.user_id = auth.uid()
      AND bm.status = 'active'::public.membership_status
      AND bm.deactivated_at IS NULL
  );
$$;

-- Storage policies only when the Storage schema exists (supabase start, not plain Docker).
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'storage' AND table_name = 'buckets'
  ) THEN
    INSERT INTO storage.buckets (id, name, public)
    VALUES ('task-proofs', 'task-proofs', false)
    ON CONFLICT (id) DO UPDATE SET public = false;
  END IF;
END $$;
