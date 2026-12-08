-- Applies against a database that already ran the migrations and the local auth stub.
-- The whole script rolls back. Any failed assertion raises and aborts the session.
--
-- auth.uid() in the Docker stub reads request.jwt.claim.sub.
BEGIN;
SET TIME ZONE 'UTC';

CREATE OR REPLACE FUNCTION pg_temp.assert_eq(p_label text, p_actual text, p_expected text)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  IF p_actual IS DISTINCT FROM p_expected THEN
    RAISE EXCEPTION '%: expected %, got %', p_label, p_expected, p_actual;
  END IF;
END;
$$;

DO $$
DECLARE
  v_owner uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa11';
  v_manager uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa12';
  v_employee uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa13';
  v_manager_invitee uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa14';
  v_employee_invitee uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa15';
  v_owner_invitee uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa16';
  v_other_member uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa17';
  v_business uuid := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb11';
  v_other_business uuid := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb12';
  v_manager_invite uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc11';
  v_employee_invite uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc12';
  v_owner_invite uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc13';
  v_expired_invite uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc14';
  v_cross_invite uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc15';
  v_membership uuid;
  v_role text;
  v_text text;
BEGIN
  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES
    (v_owner, 'owner-invite@farm.test', '{"full_name":"Owner"}'::jsonb),
    (v_manager, 'manager-invite@farm.test', '{"full_name":"Manager"}'::jsonb),
    (v_employee, 'employee-invite@farm.test', '{"full_name":"Employee"}'::jsonb),
    (v_manager_invitee, 'new.manager@farm.test', '{"full_name":"New Manager"}'::jsonb),
    (v_employee_invitee, 'new.employee@farm.test', '{"full_name":"New Employee"}'::jsonb),
    (v_owner_invitee, 'new.owner@farm.test', '{"full_name":"New Owner"}'::jsonb),
    (v_other_member, 'other.member@farm.test', '{"full_name":"Other"}'::jsonb);

  INSERT INTO public.businesses (id, name, owner_id)
  VALUES
    (v_business, 'Invite Farm', v_owner),
    (v_other_business, 'Other Farm', v_owner);

  INSERT INTO public.business_memberships (business_id, user_id, role, status)
  VALUES
    (v_business, v_owner, 'owner', 'active'),
    (v_business, v_manager, 'manager', 'active'),
    (v_business, v_employee, 'employee', 'active'),
    (v_other_business, v_other_member, 'employee', 'active');

  INSERT INTO public.invitations (
    id, business_id, contact_info, role, token, status, expires_at
  ) VALUES
    (v_manager_invite, v_business, 'new.manager@farm.test', 'manager', 'token-manager', 'pending', now() + interval '7 days'),
    (v_employee_invite, v_business, 'new.employee@farm.test', 'employee', 'token-employee', 'pending', now() + interval '7 days'),
    (v_owner_invite, v_business, 'new.owner@farm.test', 'owner', 'token-owner', 'pending', now() + interval '7 days'),
    (v_expired_invite, v_business, 'old@farm.test', 'manager', 'token-expired', 'pending', now() - interval '1 day'),
    (v_cross_invite, v_business, 'cross@farm.test', 'manager', 'token-cross', 'pending', now() + interval '7 days');

  PERFORM set_config('request.jwt.claim.sub', '', true);
  BEGIN
    PERFORM public.accept_invitation('token-manager');
    RAISE EXCEPTION 'unauthenticated accept should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'not_authenticated' THEN
      RAISE;
    END IF;
  END;

  PERFORM set_config('request.jwt.claim.sub', v_manager_invitee::text, true);
  BEGIN
    PERFORM public.accept_invitation('token-expired');
    RAISE EXCEPTION 'expired accept should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'invalid_or_expired_invitation' THEN
      RAISE;
    END IF;
  END;

  v_membership := public.accept_invitation('token-manager');
  SELECT role::text INTO v_role
  FROM public.business_memberships
  WHERE id = v_membership;
  PERFORM pg_temp.assert_eq('manager invite keeps manager', v_role, 'manager');
  PERFORM pg_temp.assert_eq(
    'manager invite is accepted',
    (SELECT status::text FROM public.invitations WHERE id = v_manager_invite),
    'accepted'
  );

  PERFORM set_config('request.jwt.claim.sub', v_employee_invitee::text, true);
  v_membership := public.accept_invitation('token-employee');
  SELECT role::text INTO v_role
  FROM public.business_memberships
  WHERE id = v_membership;
  PERFORM pg_temp.assert_eq('employee invite keeps employee', v_role, 'employee');

  PERFORM set_config('request.jwt.claim.sub', v_owner_invitee::text, true);
  v_membership := public.accept_invitation('token-owner');
  SELECT role::text INTO v_role
  FROM public.business_memberships
  WHERE id = v_membership;
  PERFORM pg_temp.assert_eq('owner invite keeps owner', v_role, 'owner');

  PERFORM set_config('request.jwt.claim.sub', v_other_member::text, true);
  BEGIN
    PERFORM public.accept_invitation('token-cross');
    RAISE EXCEPTION 'cross-business accept should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'already_member_of_another_business' THEN
      RAISE;
    END IF;
  END;
  PERFORM pg_temp.assert_eq(
    'cross invite does not add a membership',
    (SELECT count(*)::text FROM public.business_memberships
      WHERE user_id = v_other_member AND business_id = v_business),
    '0'
  );
  PERFORM pg_temp.assert_eq(
    'cross invite stays pending',
    (SELECT status::text FROM public.invitations WHERE id = v_cross_invite),
    'pending'
  );

  PERFORM set_config('request.jwt.claim.sub', v_employee::text, true);
  BEGIN
    SELECT contact_info INTO v_text
    FROM public.get_invitation_for_delivery(v_cross_invite);
    RAISE EXCEPTION 'employee delivery should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'not_authorized' THEN
      RAISE;
    END IF;
  END;

  PERFORM set_config('request.jwt.claim.sub', v_manager::text, true);
  SELECT contact_info, token INTO v_text, v_role
  FROM public.get_invitation_for_delivery(v_cross_invite);
  PERFORM pg_temp.assert_eq('manager can read invite contact', v_text, 'cross@farm.test');
  PERFORM pg_temp.assert_eq('manager can read invite token', v_role, 'token-cross');

  UPDATE public.business_memberships
  SET deactivated_at = now()
  WHERE user_id = v_manager AND business_id = v_business;

  BEGIN
    SELECT contact_info INTO v_text
    FROM public.get_invitation_for_delivery(v_cross_invite);
    RAISE EXCEPTION 'deactivated manager delivery should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'not_authorized' THEN
      RAISE;
    END IF;
  END;

  PERFORM set_config('request.jwt.claim.sub', v_owner::text, true);
  SELECT role::text INTO v_role
  FROM public.get_invitation_for_delivery(v_cross_invite);
  PERFORM pg_temp.assert_eq('owner can read invited role', v_role, 'manager');

  BEGIN
    SELECT contact_info INTO v_text
    FROM public.get_invitation_for_delivery('dddddddd-dddd-4ddd-8ddd-dddddddddd99');
    RAISE EXCEPTION 'missing invite delivery should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'not_authorized' THEN
      RAISE;
    END IF;
  END;

  PERFORM set_config('request.jwt.claim.sub', '', true);
  BEGIN
    SELECT contact_info INTO v_text
    FROM public.get_invitation_for_delivery(v_cross_invite);
    RAISE EXCEPTION 'unauthenticated delivery should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'not_authenticated' THEN
      RAISE;
    END IF;
  END;

  INSERT INTO auth.users (id, email)
  VALUES
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa18', 'Cross@Farm.test'),
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa19', 'old@farm.test');

  PERFORM set_config('request.jwt.claim.sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa18', true);
  PERFORM pg_temp.assert_eq(
    'pending invite matches email ignoring case',
    public.get_pending_invitation_for_current_user(),
    'token-cross'
  );

  INSERT INTO public.invitations (
    business_id, contact_info, role, token, status, expires_at, created_at
  ) VALUES (
    v_business,
    'cross@farm.test',
    'employee',
    'token-cross-newer',
    'pending',
    now() + interval '7 days',
    now() + interval '1 minute'
  );
  PERFORM pg_temp.assert_eq(
    'newest pending invite wins',
    public.get_pending_invitation_for_current_user(),
    'token-cross-newer'
  );

  PERFORM set_config('request.jwt.claim.sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa19', true);
  PERFORM pg_temp.assert_eq(
    'expired invite is not pending',
    COALESCE(public.get_pending_invitation_for_current_user(), ''),
    ''
  );

  PERFORM set_config('request.jwt.claim.sub', v_employee_invitee::text, true);
  PERFORM pg_temp.assert_eq(
    'accepted invite is not pending',
    COALESCE(public.get_pending_invitation_for_current_user(), ''),
    ''
  );

  PERFORM set_config('request.jwt.claim.sub', '', true);
  BEGIN
    PERFORM public.get_pending_invitation_for_current_user();
    RAISE EXCEPTION 'unauthenticated lookup should fail';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'not_authenticated' THEN
      RAISE;
    END IF;
  END;
END;
$$;
