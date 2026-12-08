-- Pending invitation for the signed-in email.
--
-- An invite link can lose its token when Supabase redirects (auth code or
-- access_token fragment, or a fallback to the site URL). After sign-in the
-- app asks this function whether auth.users.email still has a pending invite
-- and, if so, opens that invite instead of company onboarding.
--
-- The token is returned only to the authenticated user whose email matches
-- invitations.contact_info. Newest pending row wins. Expired and accepted
-- rows are ignored.

CREATE INDEX IF NOT EXISTS invitations_pending_email_idx
  ON public.invitations (lower(trim(contact_info)), created_at DESC)
  WHERE status = 'pending';

CREATE OR REPLACE FUNCTION public.get_pending_invitation_for_current_user()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_email text;
  v_token text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '28000';
  END IF;

  SELECT lower(trim(u.email)) INTO v_email
  FROM auth.users u
  WHERE u.id = auth.uid();

  IF v_email IS NULL OR v_email = '' THEN
    RETURN NULL;
  END IF;

  SELECT i.token INTO v_token
  FROM public.invitations i
  WHERE i.status = 'pending'::public.invitation_status
    AND i.expires_at > now()
    AND lower(trim(i.contact_info)) = v_email
  ORDER BY i.created_at DESC
  LIMIT 1;

  RETURN v_token;
END;
$$;

REVOKE ALL ON FUNCTION public.get_pending_invitation_for_current_user() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_pending_invitation_for_current_user() FROM anon;
GRANT EXECUTE ON FUNCTION public.get_pending_invitation_for_current_user() TO authenticated;

COMMENT ON FUNCTION public.get_pending_invitation_for_current_user() IS
  'Newest pending invitation token for the signed-in user''s email, or null.';
