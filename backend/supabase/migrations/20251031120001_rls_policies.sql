-- Farm Manager: RLS helpers and policies

-- Membership helpers (SECURITY DEFINER so policies can use them without recursion issues)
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
  );
$$;

CREATE OR REPLACE FUNCTION public.member_role(p_business_id uuid)
RETURNS public.membership_role
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT bm.role
  FROM public.business_memberships bm
  WHERE bm.business_id = p_business_id
    AND bm.user_id = auth.uid()
    AND bm.status = 'active'::public.membership_status
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.is_manager_or_owner(p_business_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.member_role(p_business_id) IN (
    'owner'::public.membership_role,
    'manager'::public.membership_role
  );
$$;

CREATE OR REPLACE FUNCTION public.is_business_owner(p_business_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.businesses b
    WHERE b.id = p_business_id
      AND b.owner_id = auth.uid()
  );
$$;

-- Share a business with another member (for profile visibility)
CREATE OR REPLACE FUNCTION public.shares_business_with(p_other_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.business_memberships mine
    INNER JOIN public.business_memberships theirs
      ON mine.business_id = theirs.business_id
    WHERE mine.user_id = auth.uid()
      AND theirs.user_id = p_other_user_id
      AND mine.status = 'active'::public.membership_status
      AND theirs.status = 'active'::public.membership_status
  );
$$;

-- Token-based invitation preview (callable before auth; validates token only)
CREATE OR REPLACE FUNCTION public.get_invitation_by_token(p_token text)
RETURNS TABLE (
  id uuid,
  business_id uuid,
  business_name text,
  contact_info text,
  role public.membership_role,
  status public.invitation_status,
  expires_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    i.id,
    i.business_id,
    b.name AS business_name,
    i.contact_info,
    i.role,
    i.status,
    i.expires_at
  FROM public.invitations i
  INNER JOIN public.businesses b ON b.id = i.business_id
  WHERE i.token = p_token
    AND i.status = 'pending'::public.invitation_status
    AND i.expires_at > now();
$$;

REVOKE ALL ON FUNCTION public.get_invitation_by_token(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_invitation_by_token(text) TO anon, authenticated;

GRANT EXECUTE ON FUNCTION public.is_active_member(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.member_role(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_manager_or_owner(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_business_owner(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.shares_business_with(uuid) TO authenticated;

-- Enable RLS
ALTER TABLE public.businesses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.business_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_completions ENABLE ROW LEVEL SECURITY;

-- businesses
CREATE POLICY businesses_select_member ON public.businesses
  FOR SELECT TO authenticated
  USING (public.is_active_member(id) OR owner_id = auth.uid());

CREATE POLICY businesses_insert_owner ON public.businesses
  FOR INSERT TO authenticated
  WITH CHECK (owner_id = auth.uid());

CREATE POLICY businesses_update_owner ON public.businesses
  FOR UPDATE TO authenticated
  USING (owner_id = auth.uid() OR public.is_business_owner(id))
  WITH CHECK (owner_id = auth.uid());

CREATE POLICY businesses_delete_owner ON public.businesses
  FOR DELETE TO authenticated
  USING (owner_id = auth.uid());

-- users_profiles
CREATE POLICY users_profiles_select ON public.users_profiles
  FOR SELECT TO authenticated
  USING (id = auth.uid() OR public.shares_business_with(id));

CREATE POLICY users_profiles_insert_self ON public.users_profiles
  FOR INSERT TO authenticated
  WITH CHECK (id = auth.uid());

CREATE POLICY users_profiles_update_self ON public.users_profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

-- business_memberships
CREATE POLICY memberships_select ON public.business_memberships
  FOR SELECT TO authenticated
  USING (public.is_active_member(business_id) OR user_id = auth.uid());

CREATE POLICY memberships_insert_manager ON public.business_memberships
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_manager_or_owner(business_id)
    OR (
      user_id = auth.uid()
      AND role = 'owner'::public.membership_role
      AND EXISTS (
        SELECT 1 FROM public.businesses b
        WHERE b.id = business_id AND b.owner_id = auth.uid()
      )
    )
  );

CREATE POLICY memberships_update_manager ON public.business_memberships
  FOR UPDATE TO authenticated
  USING (public.is_manager_or_owner(business_id))
  WITH CHECK (public.is_manager_or_owner(business_id));

CREATE POLICY memberships_delete_manager ON public.business_memberships
  FOR DELETE TO authenticated
  USING (public.is_manager_or_owner(business_id));

-- invitations (no direct anon SELECT; use get_invitation_by_token RPC)
CREATE POLICY invitations_select_member ON public.invitations
  FOR SELECT TO authenticated
  USING (public.is_active_member(business_id));

CREATE POLICY invitations_insert_manager ON public.invitations
  FOR INSERT TO authenticated
  WITH CHECK (public.is_manager_or_owner(business_id));

CREATE POLICY invitations_update_manager ON public.invitations
  FOR UPDATE TO authenticated
  USING (public.is_manager_or_owner(business_id))
  WITH CHECK (public.is_manager_or_owner(business_id));

CREATE POLICY invitations_delete_manager ON public.invitations
  FOR DELETE TO authenticated
  USING (public.is_manager_or_owner(business_id));

-- tasks
CREATE POLICY tasks_select_member ON public.tasks
  FOR SELECT TO authenticated
  USING (public.is_active_member(business_id));

CREATE POLICY tasks_insert_manager ON public.tasks
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_manager_or_owner(business_id)
    AND created_by = auth.uid()
  );

CREATE POLICY tasks_update_manager ON public.tasks
  FOR UPDATE TO authenticated
  USING (public.is_manager_or_owner(business_id))
  WITH CHECK (public.is_manager_or_owner(business_id));

CREATE POLICY tasks_delete_manager ON public.tasks
  FOR DELETE TO authenticated
  USING (public.is_manager_or_owner(business_id));

-- task_completions
CREATE POLICY task_completions_select ON public.task_completions
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.tasks t
      WHERE t.id = task_id AND public.is_active_member(t.business_id)
    )
  );

CREATE POLICY task_completions_insert ON public.task_completions
  FOR INSERT TO authenticated
  WITH CHECK (
    completed_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.tasks t
      WHERE t.id = task_id
        AND public.is_active_member(t.business_id)
        AND (
          public.is_manager_or_owner(t.business_id)
          OR t.assignee_id = auth.uid()
        )
    )
  );

CREATE POLICY task_completions_update_own_or_manager ON public.task_completions
  FOR UPDATE TO authenticated
  USING (
    completed_by = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.tasks t
      WHERE t.id = task_id AND public.is_manager_or_owner(t.business_id)
    )
  )
  WITH CHECK (
    completed_by = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.tasks t
      WHERE t.id = task_id AND public.is_manager_or_owner(t.business_id)
    )
  );

CREATE POLICY task_completions_delete_manager ON public.task_completions
  FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.tasks t
      WHERE t.id = task_id AND public.is_manager_or_owner(t.business_id)
    )
  );
