-- Keep the invited membership role, and expose a manager-only delivery read.
--
-- accept_invitation used to map owner and manager onto employee, and the
-- remaining role is already employee, so every invitation became an employee
-- membership. The role on the invitation is now stored as invited.
--
-- get_invitation_for_delivery is the authorization check for the send-invite
-- Edge Function. SELECT RLS on invitations allows any active member to read a
-- row, so the function does not use that policy. It returns the row only when
-- the JWT subject is an active manager or owner of the invitation's business.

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
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '28000';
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
    v_inv.role,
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

REVOKE ALL ON FUNCTION public.accept_invitation(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.accept_invitation(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_invitation_for_delivery(p_invitation_id uuid)
RETURNS TABLE (
  id uuid,
  business_id uuid,
  contact_info text,
  role public.membership_role,
  token text,
  status public.invitation_status,
  expires_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '28000';
  END IF;

  IF p_invitation_id IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.invitations i
    WHERE i.id = p_invitation_id
      AND public.is_manager_or_owner(i.business_id)
      AND public.is_active_member(i.business_id)
  ) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    i.id,
    i.business_id,
    i.contact_info,
    i.role,
    i.token,
    i.status,
    i.expires_at
  FROM public.invitations i
  WHERE i.id = p_invitation_id;
END;
$$;

REVOKE ALL ON FUNCTION public.get_invitation_for_delivery(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_invitation_for_delivery(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.get_invitation_for_delivery(uuid) TO authenticated;

COMMENT ON FUNCTION public.accept_invitation(text) IS
  'Accepts a pending invitation and stores invitations.role on the membership.';

COMMENT ON FUNCTION public.get_invitation_for_delivery(uuid) IS
  'Invitation row for send-invite. Caller must be an active manager or owner.';
