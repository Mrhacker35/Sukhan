-- Sukhan shared authentication and poet self-registration
-- Apply this migration in Supabase SQL Editor after reviewing it.
-- It does not create or grant any admin role. Admin authority remains in app_metadata.role.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS account_type text NOT NULL DEFAULT 'reader';

ALTER TABLE public.poets
  ADD COLUMN IF NOT EXISTS user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS pen_name text,
  ADD COLUMN IF NOT EXISTS city text,
  ADD COLUMN IF NOT EXISTS institution text;

CREATE UNIQUE INDEX IF NOT EXISTS poets_user_id_unique
  ON public.poets(user_id)
  WHERE user_id IS NOT NULL;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_account_type_check;
ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_account_type_check
  CHECK (account_type IN ('reader', 'poet'));

-- Each new Auth account receives a profile. Poet accounts also receive an
-- unpublished poet record linked to the same Auth user UUID.
CREATE OR REPLACE FUNCTION public.handle_sukhan_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  selected_type text;
  real_name text;
BEGIN
  selected_type := COALESCE(NEW.raw_user_meta_data->>'account_type', 'reader');
  IF selected_type NOT IN ('reader', 'poet') THEN
    selected_type := 'reader';
  END IF;

  real_name := COALESCE(
    NULLIF(btrim(NEW.raw_user_meta_data->>'real_name'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data->>'display_name'), ''),
    split_part(COALESCE(NEW.email, ''), '@', 1)
  );

  INSERT INTO public.profiles (id, display_name, account_type)
  VALUES (NEW.id, real_name, selected_type)
  ON CONFLICT (id) DO NOTHING;

  IF selected_type = 'poet' THEN
    INSERT INTO public.poets (
      id, user_id, name, pen_name, city, institution,
      birth_date, is_published
    )
    VALUES (
      NEW.id,
      NEW.id,
      real_name,
      NULLIF(btrim(NEW.raw_user_meta_data->>'pen_name'), ''),
      NULLIF(btrim(NEW.raw_user_meta_data->>'city'), ''),
      NULLIF(btrim(NEW.raw_user_meta_data->>'institution'), ''),
      NULLIF(NEW.raw_user_meta_data->>'birth_date', '')::date,
      false
    )
    ON CONFLICT (id) DO NOTHING;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_sukhan_auth_user_created ON auth.users;
CREATE TRIGGER on_sukhan_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_sukhan_new_user();

-- Poets may view and edit only their own linked profile. Public readers still
-- see only published poet profiles under the existing public-read policy.
DROP POLICY IF EXISTS "Poets read own profile" ON public.poets;
CREATE POLICY "Poets read own profile"
  ON public.poets FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Poets update own profile" ON public.poets;
CREATE POLICY "Poets update own profile"
  ON public.poets FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Prevent a poet from publishing their own profile or changing its ownership.
CREATE OR REPLACE FUNCTION public.protect_sukhan_poet_approval()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_sukhan_admin() THEN
    IF NEW.is_published IS DISTINCT FROM OLD.is_published THEN
      RAISE EXCEPTION 'Only Sukhan administrators may approve or publish poet profiles';
    END IF;
    IF NEW.user_id IS DISTINCT FROM OLD.user_id OR NEW.id IS DISTINCT FROM OLD.id THEN
      RAISE EXCEPTION 'Poet account ownership cannot be changed';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_sukhan_poet_approval ON public.poets;
CREATE TRIGGER protect_sukhan_poet_approval
  BEFORE UPDATE ON public.poets
  FOR EACH ROW EXECUTE PROCEDURE public.protect_sukhan_poet_approval();
