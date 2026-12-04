-- Private task-proofs reads/writes, and manager review of submitted assignments.
--
-- Object path (no public URL):
--   {business_id}/{task_id}/{employee_id}/{photo|signature}/{file}
--
-- review_assignment is the client entry point. A BEFORE UPDATE trigger also
-- blocks employees from approving or rejecting their own submission and writes
-- the audit event plus the employee notification, so a direct status update
-- cannot skip that record.

COMMENT ON COLUMN public.task_completions.photo_url IS
  'Object path in the private task-proofs bucket: {business_id}/{task_id}/{employee_id}/photo/{file}.';

COMMENT ON COLUMN public.task_completions.signature_url IS
  'Object path in the private task-proofs bucket: {business_id}/{task_id}/{employee_id}/signature/{file}.';

CREATE OR REPLACE FUNCTION public.uuid_or_null(p_value text)
RETURNS uuid
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_value ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      THEN p_value::uuid
    ELSE NULL
  END;
$$;

GRANT EXECUTE ON FUNCTION public.uuid_or_null(text) TO authenticated;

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
    ELSE
      IF NEW.completed_at IS NULL THEN
        NEW.completed_at := now();
      END IF;
      NEW.rejection_reason := NULL;
      v_event := 'completion_approved'::public.audit_event_type;
      v_notify_title := 'Proof approved';
      v_notify_body := v_task_title;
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
        || '-' || clock_timestamp()::text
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

DROP TRIGGER IF EXISTS task_assignments_guard_status ON public.task_assignments;
CREATE TRIGGER task_assignments_guard_status
  BEFORE UPDATE OF status ON public.task_assignments
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_assignment_status();

CREATE OR REPLACE FUNCTION public.review_assignment(
  p_assignment_id uuid,
  p_decision text,
  p_reason text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_assignment public.task_assignments%ROWTYPE;
  v_business_id uuid;
  v_status public.assignment_status;
  v_reason text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;

  IF p_decision IS NULL OR p_decision NOT IN ('completed', 'rejected') THEN
    RAISE EXCEPTION 'invalid_decision';
  END IF;

  SELECT * INTO v_assignment
  FROM public.task_assignments
  WHERE id = p_assignment_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'assignment_not_found';
  END IF;

  SELECT t.business_id INTO v_business_id
  FROM public.tasks t
  WHERE t.id = v_assignment.task_id;

  IF v_business_id IS NULL OR NOT public.is_manager_or_owner(v_business_id) THEN
    RAISE EXCEPTION 'not_authorized';
  END IF;

  IF v_assignment.status <> 'submitted'::public.assignment_status THEN
    RAISE EXCEPTION 'assignment_not_submitted';
  END IF;

  v_status := p_decision::public.assignment_status;
  v_reason := NULLIF(trim(COALESCE(p_reason, '')), '');

  UPDATE public.task_assignments
  SET status = v_status,
      rejection_reason = CASE
        WHEN v_status = 'rejected'::public.assignment_status THEN v_reason
        ELSE NULL
      END,
      completed_at = CASE
        WHEN v_status = 'completed'::public.assignment_status THEN now()
        ELSE NULL
      END
  WHERE id = p_assignment_id
  RETURNING * INTO v_assignment;

  RETURN to_jsonb(v_assignment);
END;
$$;

REVOKE ALL ON FUNCTION public.review_assignment(uuid, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.review_assignment(uuid, text, text) TO authenticated;

-- Tasks created with only assignee_id (seed data, older clients) still need a row.
INSERT INTO public.task_assignments (task_id, employee_id, status)
SELECT t.id, t.assignee_id, 'pending'::public.assignment_status
FROM public.tasks t
WHERE t.assignee_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1
    FROM public.task_assignments a
    WHERE a.task_id = t.id
      AND a.employee_id = t.assignee_id
  )
ON CONFLICT (task_id, employee_id) DO NOTHING;

-- Storage policies exist only when Supabase Storage is installed.
-- Plain Docker Postgres (schema review) skips this block.
DO $migration$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.tables
    WHERE table_schema = 'storage'
      AND table_name = 'objects'
  ) THEN
    RETURN;
  END IF;

  INSERT INTO storage.buckets (id, name, public)
  VALUES ('task-proofs', 'task-proofs', false)
  ON CONFLICT (id) DO UPDATE
    SET public = false;

  EXECUTE $fn$
    CREATE OR REPLACE FUNCTION public.can_read_task_proof(p_name text)
    RETURNS boolean
    LANGUAGE sql
    STABLE
    SECURITY DEFINER
    SET search_path = public
    AS $body$
      SELECT EXISTS (
        SELECT 1
        FROM public.tasks t
        WHERE t.id = public.uuid_or_null((storage.foldername(p_name))[2])
          AND t.business_id = public.uuid_or_null((storage.foldername(p_name))[1])
          AND public.is_active_member(t.business_id)
      );
    $body$;
  $fn$;

  EXECUTE $fn$
    CREATE OR REPLACE FUNCTION public.can_upload_task_proof(p_name text)
    RETURNS boolean
    LANGUAGE sql
    STABLE
    SECURITY DEFINER
    SET search_path = public
    AS $body$
      SELECT
        cardinality(storage.foldername(p_name)) >= 4
        AND (storage.foldername(p_name))[4] IN ('photo', 'signature')
        AND public.uuid_or_null((storage.foldername(p_name))[3]) = auth.uid()
        AND EXISTS (
          SELECT 1
          FROM public.task_assignments a
          INNER JOIN public.tasks t ON t.id = a.task_id
          WHERE t.id = public.uuid_or_null((storage.foldername(p_name))[2])
            AND t.business_id = public.uuid_or_null((storage.foldername(p_name))[1])
            AND a.employee_id = auth.uid()
        );
    $body$;
  $fn$;

  EXECUTE 'GRANT EXECUTE ON FUNCTION public.can_read_task_proof(text) TO authenticated';
  EXECUTE 'GRANT EXECUTE ON FUNCTION public.can_upload_task_proof(text) TO authenticated';

  EXECUTE 'ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY';

  EXECUTE 'DROP POLICY IF EXISTS task_proofs_select ON storage.objects';
  EXECUTE $policy$
    CREATE POLICY task_proofs_select ON storage.objects
      FOR SELECT TO authenticated
      USING (
        bucket_id = 'task-proofs'
        AND public.can_read_task_proof(name)
      )
  $policy$;

  EXECUTE 'DROP POLICY IF EXISTS task_proofs_insert ON storage.objects';
  EXECUTE $policy$
    CREATE POLICY task_proofs_insert ON storage.objects
      FOR INSERT TO authenticated
      WITH CHECK (
        bucket_id = 'task-proofs'
        AND public.can_upload_task_proof(name)
      )
  $policy$;

  EXECUTE 'DROP POLICY IF EXISTS task_proofs_update ON storage.objects';
  EXECUTE $policy$
    CREATE POLICY task_proofs_update ON storage.objects
      FOR UPDATE TO authenticated
      USING (
        bucket_id = 'task-proofs'
        AND public.can_upload_task_proof(name)
      )
      WITH CHECK (
        bucket_id = 'task-proofs'
        AND public.can_upload_task_proof(name)
      )
  $policy$;

  EXECUTE 'DROP POLICY IF EXISTS task_proofs_delete ON storage.objects';
  EXECUTE $policy$
    CREATE POLICY task_proofs_delete ON storage.objects
      FOR DELETE TO authenticated
      USING (
        bucket_id = 'task-proofs'
        AND public.can_upload_task_proof(name)
      )
  $policy$;
END
$migration$;
