-- Local demo workspace. Sign in with email OTP (Mailpit). Password is also set to Farmtest1!
--   mara.admin@farm.test   owner  — create tasks and invite teammates
--   sam.fields@farm.test   employee
--   jordan.crew@farm.test  employee

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

DO $$
DECLARE
  v_owner uuid := '11111111-1111-4111-8111-111111111111';
  v_sam uuid := '22222222-2222-4222-8222-222222222222';
  v_jordan uuid := '33333333-3333-4333-8333-333333333333';
  v_business uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  v_password text := extensions.crypt('Farmtest1!', extensions.gen_salt('bf'));
BEGIN
  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change,
    is_sso_user, is_anonymous
  )
  VALUES
    (
      '00000000-0000-0000-0000-000000000000', v_owner, 'authenticated', 'authenticated',
      'mara.admin@farm.test', v_password, now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      '{"full_name":"Mara Admin"}'::jsonb,
      now(), now(), '', '', '', '', false, false
    ),
    (
      '00000000-0000-0000-0000-000000000000', v_sam, 'authenticated', 'authenticated',
      'sam.fields@farm.test', v_password, now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      '{"full_name":"Sam Fields"}'::jsonb,
      now(), now(), '', '', '', '', false, false
    ),
    (
      '00000000-0000-0000-0000-000000000000', v_jordan, 'authenticated', 'authenticated',
      'jordan.crew@farm.test', v_password, now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      '{"full_name":"Jordan Crew"}'::jsonb,
      now(), now(), '', '', '', '', false, false
    )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO auth.identities (user_id, provider, provider_id, identity_data, last_sign_in_at, created_at, updated_at)
  VALUES
    (v_owner, 'email', v_owner::text, jsonb_build_object('sub', v_owner::text, 'email', 'mara.admin@farm.test'), now(), now(), now()),
    (v_sam, 'email', v_sam::text, jsonb_build_object('sub', v_sam::text, 'email', 'sam.fields@farm.test'), now(), now(), now()),
    (v_jordan, 'email', v_jordan::text, jsonb_build_object('sub', v_jordan::text, 'email', 'jordan.crew@farm.test'), now(), now(), now())
  ON CONFLICT (provider_id, provider) DO NOTHING;

  UPDATE public.users_profiles
  SET full_name = 'Mara Admin', role = 'owner'
  WHERE id = v_owner;
  UPDATE public.users_profiles
  SET full_name = 'Sam Fields', role = 'employee'
  WHERE id = v_sam;
  UPDATE public.users_profiles
  SET full_name = 'Jordan Crew', role = 'employee'
  WHERE id = v_jordan;

  INSERT INTO public.businesses (id, name, type, owner_id)
  VALUES (v_business, 'North Pasture Farm', 'farm', v_owner)
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.business_memberships (business_id, user_id, role, status)
  VALUES
    (v_business, v_owner, 'owner', 'active'),
    (v_business, v_sam, 'employee', 'active'),
    (v_business, v_jordan, 'employee', 'active')
  ON CONFLICT (business_id, user_id) DO UPDATE
    SET role = EXCLUDED.role, status = 'active';

  INSERT INTO public.tasks (
    id, business_id, title, description, assignee_id, priority, recurrence_rule,
    proof_required, due_date, created_by
  )
  VALUES
    (
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1', v_business,
      'Check the north fence',
      'Walk the north line and photograph any broken posts.',
      v_sam, 'high', 'none', ARRAY['photo']::public.proof_type[],
      now() + interval '1 day', v_owner
    ),
    (
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', v_business,
      'Morning livestock count',
      'Count cattle in the east paddock before noon.',
      v_sam, 'medium', 'none', ARRAY['gps']::public.proof_type[],
      now() + interval '6 hours', v_owner
    ),
    (
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3', v_business,
      'Log irrigation run',
      'Confirm the west pivot finished and capture a signature.',
      v_jordan, 'medium', 'none', ARRAY['signature']::public.proof_type[],
      now() - interval '1 day', v_owner
    ),
    (
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb4', v_business,
      'Restock the tool shed',
      'Note missing hand tools and mark the task complete on site.',
      v_jordan, 'low', 'none', ARRAY['photo','gps']::public.proof_type[],
      now() + interval '2 days', v_owner
    )
  ON CONFLICT (id) DO NOTHING;

  -- Photo, signature, and photo+GPS tasks wait for Mara to approve.
  -- Morning livestock count completes as soon as Sam submits GPS.
  UPDATE public.tasks
  SET requires_approval = true
  WHERE id IN (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb4'
  );

  INSERT INTO public.task_assignments (task_id, employee_id, status)
  VALUES
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1', v_sam, 'pending'),
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', v_sam, 'pending'),
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3', v_jordan, 'pending'),
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb4', v_jordan, 'pending')
  ON CONFLICT (task_id, employee_id) DO NOTHING;
END $$;
