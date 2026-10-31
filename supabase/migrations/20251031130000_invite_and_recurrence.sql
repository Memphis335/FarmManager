-- Accept invitation after auth; link recurring task instances to templates

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS recurrence_parent_id uuid
    REFERENCES public.tasks (id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS tasks_recurrence_parent_id_idx
  ON public.tasks (recurrence_parent_id);

CREATE OR REPLACE FUNCTION public.accept_invitation(p_token text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_inv public.invitations%ROWTYPE;
  v_membership_id uuid;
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

  INSERT INTO public.business_memberships (business_id, user_id, role, status)
  VALUES (v_inv.business_id, auth.uid(), v_inv.role, 'active'::public.membership_status)
  ON CONFLICT (business_id, user_id) DO UPDATE
    SET role = EXCLUDED.role,
        status = 'active'::public.membership_status,
        updated_at = now()
  RETURNING id INTO v_membership_id;

  UPDATE public.invitations
  SET status = 'accepted'::public.invitation_status,
      updated_at = now()
  WHERE id = v_inv.id;

  RETURN v_membership_id;
END;
$$;

REVOKE ALL ON FUNCTION public.accept_invitation(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.accept_invitation(text) TO authenticated;
