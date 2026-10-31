-- Farm Manager: core schema, indexes, updated_at triggers

-- Extensions
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Enums
CREATE TYPE public.business_type AS ENUM ('farm', 'company', 'cooperative', 'other');

CREATE TYPE public.profile_role AS ENUM ('owner', 'manager', 'employee');

CREATE TYPE public.membership_role AS ENUM ('owner', 'manager', 'employee');

CREATE TYPE public.membership_status AS ENUM ('active', 'pending_invite');

CREATE TYPE public.invitation_status AS ENUM ('pending', 'accepted', 'expired', 'revoked');

CREATE TYPE public.task_priority AS ENUM ('low', 'medium', 'high', 'critical');

CREATE TYPE public.task_recurrence AS ENUM ('none', 'daily', 'weekly', 'monthly');

CREATE TYPE public.proof_type AS ENUM ('photo', 'signature', 'gps');

CREATE TYPE public.sync_status AS ENUM ('pending', 'synced', 'failed');

-- Businesses
CREATE TABLE public.businesses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  type public.business_type NOT NULL DEFAULT 'farm',
  owner_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX businesses_owner_id_idx ON public.businesses (owner_id);

-- User profiles (1:1 with auth.users)
CREATE TABLE public.users_profiles (
  id uuid PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  full_name text,
  avatar_url text,
  phone text,
  role public.profile_role NOT NULL DEFAULT 'employee',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Business memberships
CREATE TABLE public.business_memberships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES public.businesses (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  role public.membership_role NOT NULL DEFAULT 'employee',
  status public.membership_status NOT NULL DEFAULT 'pending_invite',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (business_id, user_id)
);

CREATE INDEX business_memberships_business_id_idx ON public.business_memberships (business_id);
CREATE INDEX business_memberships_user_id_idx ON public.business_memberships (user_id);
CREATE INDEX business_memberships_business_user_status_idx
  ON public.business_memberships (business_id, user_id, status);

-- Invitations
CREATE TABLE public.invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES public.businesses (id) ON DELETE CASCADE,
  contact_info text NOT NULL,
  role public.membership_role NOT NULL DEFAULT 'employee',
  token text NOT NULL UNIQUE DEFAULT encode(gen_random_bytes(32), 'hex'),
  status public.invitation_status NOT NULL DEFAULT 'pending',
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '14 days'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX invitations_business_id_idx ON public.invitations (business_id);
CREATE INDEX invitations_token_idx ON public.invitations (token) WHERE status = 'pending';

-- Tasks
CREATE TABLE public.tasks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES public.businesses (id) ON DELETE CASCADE,
  title text NOT NULL,
  description text,
  assignee_id uuid REFERENCES auth.users (id) ON DELETE SET NULL,
  priority public.task_priority NOT NULL DEFAULT 'medium',
  recurrence_rule public.task_recurrence NOT NULL DEFAULT 'none',
  proof_required public.proof_type[] NOT NULL DEFAULT '{}',
  due_date timestamptz,
  created_by uuid NOT NULL REFERENCES auth.users (id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX tasks_business_id_idx ON public.tasks (business_id);
CREATE INDEX tasks_assignee_id_idx ON public.tasks (assignee_id);
CREATE INDEX tasks_due_date_idx ON public.tasks (due_date);
CREATE INDEX tasks_business_due_date_idx ON public.tasks (business_id, due_date);

-- Task completions
CREATE TABLE public.task_completions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id uuid NOT NULL REFERENCES public.tasks (id) ON DELETE CASCADE,
  completed_by uuid NOT NULL REFERENCES auth.users (id) ON DELETE RESTRICT,
  completed_at timestamptz NOT NULL DEFAULT now(),
  photo_url text,
  signature_url text,
  gps_lat double precision,
  gps_lng double precision,
  sync_status public.sync_status NOT NULL DEFAULT 'pending',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX task_completions_task_id_idx ON public.task_completions (task_id);
CREATE INDEX task_completions_completed_by_idx ON public.task_completions (completed_by);
CREATE INDEX task_completions_sync_status_idx ON public.task_completions (sync_status);

-- updated_at trigger helper
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER businesses_set_updated_at
  BEFORE UPDATE ON public.businesses
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER users_profiles_set_updated_at
  BEFORE UPDATE ON public.users_profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER business_memberships_set_updated_at
  BEFORE UPDATE ON public.business_memberships
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER invitations_set_updated_at
  BEFORE UPDATE ON public.invitations
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER tasks_set_updated_at
  BEFORE UPDATE ON public.tasks
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER task_completions_set_updated_at
  BEFORE UPDATE ON public.task_completions
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.users_profiles (id, full_name, avatar_url)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', NEW.email),
    NEW.raw_user_meta_data ->> 'avatar_url'
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
