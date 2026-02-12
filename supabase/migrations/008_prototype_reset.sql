-- 008_prototype_reset.sql
-- Prototype-only admin reset endpoint for non-auth public tables.

CREATE TABLE IF NOT EXISTS public.app_admins (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.app_admins ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS app_admins_select_self ON public.app_admins;
CREATE POLICY app_admins_select_self ON public.app_admins
FOR SELECT
USING (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.reset_all_data()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  caller uuid := auth.uid();
BEGIN
  IF caller IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.'
      USING ERRCODE = '28000';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.app_admins
    WHERE user_id = caller
  ) THEN
    RAISE EXCEPTION 'Only prototype admins can reset data.'
      USING ERRCODE = '42501';
  END IF;

  TRUNCATE TABLE
    public.reports,
    public.blocks,
    public.entry_attachments,
    public.entry_targets,
    public.entries,
    public.group_memberships,
    public.groups,
    public.connections,
    public.notification_settings,
    public.profiles
  RESTART IDENTITY CASCADE;
END;
$$;

GRANT EXECUTE ON FUNCTION public.reset_all_data() TO authenticated;

SELECT pg_notify('pgrst', 'reload schema');
