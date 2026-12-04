-- Profile row for a new auth user, including Google sign-in.
--
-- Web OAuth (GoTrue userinfo) stores full_name and avatar_url.
-- Native ID tokens store the Google JWT claims name, picture, given_name,
-- and family_name. The original trigger only read full_name and avatar_url,
-- so a Google account came through with the email as the display name and
-- no photo.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  meta jsonb := COALESCE(NEW.raw_user_meta_data, '{}'::jsonb);
  display_name text;
  photo text;
BEGIN
  display_name := COALESCE(
    NULLIF(meta ->> 'full_name', ''),
    NULLIF(meta ->> 'name', ''),
    NULLIF(
      trim(concat_ws(' ', meta ->> 'given_name', meta ->> 'family_name')),
      ''
    ),
    NULLIF(NEW.email, '')
  );
  photo := COALESCE(
    NULLIF(meta ->> 'avatar_url', ''),
    NULLIF(meta ->> 'picture', '')
  );

  INSERT INTO public.users_profiles (id, full_name, avatar_url)
  VALUES (NEW.id, display_name, photo);
  RETURN NEW;
END;
$$;
