-- Applies against a database that already ran the migrations and the local auth stub.
-- The whole script rolls back. Any failed assertion raises and aborts the session.
BEGIN;
SET TIME ZONE 'UTC';

CREATE OR REPLACE FUNCTION pg_temp.assert_eq(p_label text, p_actual bigint, p_expected bigint)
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
  v_owner uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa01';
  v_employee uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa02';
  v_business uuid := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb01';
  v_due_soon uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc01';
  v_overdue uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc02';
  v_later uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc03';
  v_cancelled uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc04';
  v_assignment uuid := 'dddddddd-dddd-4ddd-8ddd-dddddddddd01';
  v_review_task uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc05';
  v_review_task_approve uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc06';
  v_review_task_muted uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccc07';
  v_review_reject uuid := 'dddddddd-dddd-4ddd-8ddd-dddddddddd02';
  v_review_approve uuid := 'dddddddd-dddd-4ddd-8ddd-dddddddddd03';
  v_review_muted uuid := 'dddddddd-dddd-4ddd-8ddd-dddddddddd04';
  v_now timestamptz := timestamptz '2026-06-15 15:00:00+00';
  v_inserted integer;
  v_count bigint;
BEGIN
  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES
    (v_owner, 'owner@farm.test', '{"full_name":"Owner"}'::jsonb),
    (v_employee, 'employee@farm.test', '{"full_name":"Employee"}'::jsonb);

  INSERT INTO public.businesses (id, name, owner_id)
  VALUES (v_business, 'Reminder Farm', v_owner);

  INSERT INTO public.business_memberships (business_id, user_id, role, status)
  VALUES
    (v_business, v_owner, 'owner', 'active'),
    (v_business, v_employee, 'employee', 'active');

  INSERT INTO public.notification_preferences (user_id, task_reminders, team_updates, daily_summary)
  VALUES
    (v_employee, false, true, false),
    (v_owner, true, false, true);

  INSERT INTO public.tasks (
    id, business_id, title, assignee_id, due_date, created_by, cancelled_at
  ) VALUES
    (v_due_soon, v_business, 'Due soon', v_employee, v_now + interval '2 hours', v_owner, NULL),
    (v_overdue, v_business, 'Overdue', v_employee, v_now - interval '2 days', v_owner, NULL),
    (v_later, v_business, 'Next week', v_employee, v_now + interval '5 days', v_owner, NULL),
    (v_cancelled, v_business, 'Cancelled', v_employee, v_now - interval '1 day', v_owner, v_now);

  INSERT INTO public.task_assignments (id, task_id, employee_id, status)
  VALUES
    (v_assignment, v_due_soon, v_employee, 'pending'),
    (gen_random_uuid(), v_overdue, v_employee, 'pending'),
    (gen_random_uuid(), v_later, v_employee, 'pending'),
    (gen_random_uuid(), v_cancelled, v_employee, 'pending');

  -- Reminders are off, so due-soon and overdue are skipped. Owner still gets a summary.
  v_inserted := public.enqueue_task_reminders(v_now);
  PERFORM pg_temp.assert_eq('first pass inserts', v_inserted, 1);
  PERFORM pg_temp.assert_eq(
    'no reminder while disabled',
    (SELECT count(*) FROM public.notifications WHERE type IN ('task_due_soon', 'task_overdue')),
    0
  );
  PERFORM pg_temp.assert_eq(
    'manager daily summary',
    (SELECT count(*) FROM public.notifications WHERE user_id = v_owner AND type = 'daily_summary'),
    1
  );
  PERFORM pg_temp.assert_eq(
    'employee summary stays off',
    (SELECT count(*) FROM public.notifications WHERE user_id = v_employee AND type = 'daily_summary'),
    0
  );

  -- Second pass the same day does not duplicate the summary.
  v_inserted := public.enqueue_task_reminders(v_now);
  PERFORM pg_temp.assert_eq('second pass is a no-op', v_inserted, 0);

  UPDATE public.notification_preferences
  SET task_reminders = true, daily_summary = true
  WHERE user_id = v_employee;

  v_inserted := public.enqueue_task_reminders(v_now);
  PERFORM pg_temp.assert_eq('reminders plus employee summary', v_inserted, 3);
  PERFORM pg_temp.assert_eq(
    'one due soon',
    (SELECT count(*) FROM public.notifications WHERE type = 'task_due_soon' AND task_id = v_due_soon),
    1
  );
  PERFORM pg_temp.assert_eq(
    'one overdue',
    (SELECT count(*) FROM public.notifications WHERE type = 'task_overdue' AND task_id = v_overdue),
    1
  );
  PERFORM pg_temp.assert_eq(
    'later task is quiet',
    (SELECT count(*) FROM public.notifications WHERE task_id = v_later),
    0
  );
  PERFORM pg_temp.assert_eq(
    'cancelled task is quiet',
    (SELECT count(*) FROM public.notifications WHERE task_id = v_cancelled),
    0
  );
  PERFORM pg_temp.assert_eq(
    'employee summary body',
    (SELECT count(*) FROM public.notifications
      WHERE user_id = v_employee AND type = 'daily_summary' AND body = '1 due today, 1 overdue.'),
    1
  );

  v_inserted := public.enqueue_task_reminders(v_now);
  PERFORM pg_temp.assert_eq('third pass does not duplicate', v_inserted, 0);

  -- Team updates off: assignment notification is dropped.
  PERFORM public.notify_user(
    v_business, v_owner, v_due_soon, NULL,
    'New task assigned', 'Due soon', 'task-assigned:owner', 'task_assigned', '{}'::jsonb
  );
  PERFORM pg_temp.assert_eq(
    'team updates off skips assign',
    (SELECT count(*) FROM public.notifications WHERE event_key = 'task-assigned:owner'),
    0
  );

  UPDATE public.notification_preferences SET team_updates = true WHERE user_id = v_owner;
  PERFORM public.notify_user(
    v_business, v_owner, v_due_soon, NULL,
    'New task assigned', 'Due soon', 'task-assigned:owner', 'task_assigned',
    '{"title":"Due soon"}'::jsonb
  );
  PERFORM pg_temp.assert_eq(
    'team updates on inserts assign',
    (SELECT count(*) FROM public.notifications
      WHERE event_key = 'task-assigned:owner' AND type = 'task_assigned' AND task_id = v_due_soon),
    1
  );

  IF EXISTS (
    SELECT 1
    FROM pg_trigger
    WHERE tgrelid = 'public.task_assignments'::regclass
      AND tgname = 'task_assignments_notify_status'
      AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'duplicate review notify trigger is still installed';
  END IF;

  -- One source of truth: submitted -> rejected|completed notifies once, with type and payload.
  INSERT INTO public.tasks (id, business_id, title, assignee_id, due_date, created_by)
  VALUES
    (v_review_task, v_business, 'Review the gate', v_employee, v_now, v_owner),
    (v_review_task_approve, v_business, 'Review the gate', v_employee, v_now, v_owner),
    (v_review_task_muted, v_business, 'Review the gate', v_employee, v_now, v_owner);

  INSERT INTO public.task_assignments (id, task_id, employee_id, status)
  VALUES
    (v_review_reject, v_review_task, v_employee, 'submitted'),
    (v_review_approve, v_review_task_approve, v_employee, 'submitted'),
    (v_review_muted, v_review_task_muted, v_employee, 'submitted');

  UPDATE public.task_assignments
  SET status = 'rejected', rejection_reason = 'Photo is too dark'
  WHERE id = v_review_reject;

  SELECT count(*) INTO v_count
  FROM public.notifications
  WHERE assignment_id = v_review_reject;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'reject review: expected 1 notification, got %', v_count;
  END IF;

  PERFORM pg_temp.assert_eq(
    'reject review type and payload',
    (SELECT count(*) FROM public.notifications
      WHERE assignment_id = v_review_reject
        AND user_id = v_employee
        AND type = 'task_rejected'
        AND title = 'Proof rejected'
        AND payload->>'status' = 'rejected'
        AND payload->>'title' = 'Review the gate'
        AND payload->>'rejection_reason' = 'Photo is too dark'),
    1
  );
  PERFORM pg_temp.assert_eq(
    'reject review audits once',
    (SELECT count(*) FROM public.audit_events
      WHERE assignment_id = v_review_reject
        AND event_type = 'completion_rejected'),
    1
  );

  -- The same row does not notify again, and review_assignment uses that same trigger.
  UPDATE public.task_assignments
  SET status = 'rejected', rejection_reason = 'Photo is too dark'
  WHERE id = v_review_reject;
  PERFORM pg_temp.assert_eq(
    'repeat reject stays at one notification',
    (SELECT count(*) FROM public.notifications WHERE assignment_id = v_review_reject),
    1
  );

  PERFORM set_config('request.jwt.claim.sub', v_owner::text, true);
  PERFORM public.review_assignment(v_review_approve, 'completed', NULL);
  SELECT count(*) INTO v_count
  FROM public.notifications
  WHERE assignment_id = v_review_approve
    AND user_id = v_employee
    AND type = 'task_approved'
    AND title = 'Proof approved'
    AND payload->>'status' = 'completed'
    AND payload->>'title' = 'Review the gate';
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'approve review: expected 1 notification, got %', v_count;
  END IF;
  PERFORM pg_temp.assert_eq(
    'approve review audits once',
    (SELECT count(*) FROM public.audit_events
      WHERE assignment_id = v_review_approve
        AND event_type = 'completion_approved'),
    1
  );

  UPDATE public.notification_preferences
  SET team_updates = false
  WHERE user_id = v_employee;

  UPDATE public.task_assignments
  SET status = 'rejected', rejection_reason = 'Try again'
  WHERE id = v_review_muted;

  PERFORM pg_temp.assert_eq(
    'team updates off skips the review notification',
    (SELECT count(*) FROM public.notifications WHERE assignment_id = v_review_muted),
    0
  );
  PERFORM pg_temp.assert_eq(
    'audit is still written when the notification is skipped',
    (SELECT count(*) FROM public.audit_events
      WHERE assignment_id = v_review_muted
        AND event_type = 'completion_rejected'),
    1
  );
END $$;

-- RLS: an employee sees and updates only their own notification rows.
DO $$
DECLARE
  v_employee uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa02';
  v_total bigint;
  v_expected bigint;
  v_visible bigint;
  v_updated integer;
  v_stolen bigint;
BEGIN
  SELECT count(*) INTO v_total FROM public.notifications;
  SELECT count(*) INTO v_expected
  FROM public.notifications
  WHERE user_id = v_employee;
  IF v_expected < 1 OR v_expected >= v_total THEN
    RAISE EXCEPTION 'fixture notifications were not split across users (employee %, total %)',
      v_expected, v_total;
  END IF;

  PERFORM set_config('request.jwt.claim.sub', v_employee::text, true);
  EXECUTE 'SET LOCAL ROLE authenticated';

  SELECT count(*) INTO v_visible FROM public.notifications;
  IF v_visible <> v_expected THEN
    RAISE EXCEPTION 'RLS select leaked or hid rows: visible %, expected %', v_visible, v_expected;
  END IF;

  UPDATE public.notifications
  SET read_at = timestamptz '2026-06-15 16:00:00+00'
  WHERE read_at IS NULL;
  GET DIAGNOSTICS v_updated = ROW_COUNT;
  IF v_updated < 1 THEN
    RAISE EXCEPTION 'employee could not mark their notification read';
  END IF;

  BEGIN
    UPDATE public.notifications
    SET user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa01'
    WHERE user_id = v_employee;
    RAISE EXCEPTION 'employee reassigned a notification';
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLERRM LIKE '%employee reassigned%' THEN
        RAISE;
      END IF;
  END;

  EXECUTE 'RESET ROLE';
  SELECT count(*) INTO v_stolen
  FROM public.notifications
  WHERE type IN ('task_due_soon', 'task_overdue', 'task_rejected')
    AND user_id IS DISTINCT FROM v_employee;
  IF v_stolen <> 0 THEN
    RAISE EXCEPTION 'notification ownership changed';
  END IF;
END $$;

ROLLBACK;
