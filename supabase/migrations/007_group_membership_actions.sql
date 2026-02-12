-- 007_group_membership_actions.sql
-- Purpose:
-- 1) Add explicit leave-group and ownership-transfer RPCs.
-- 2) Extend get_my_groups() payload with owner_id and membership status.
-- 3) Repair group RLS circular dependency for owner membership bootstrap.
-- 4) Refresh PostgREST schema cache.

DROP POLICY IF EXISTS groups_select ON public.groups;
CREATE POLICY groups_select ON public.groups
FOR SELECT
USING (owner_id = auth.uid() OR public.is_group_member(id, auth.uid()));

DROP POLICY IF EXISTS memberships_insert ON public.group_memberships;
DROP POLICY IF EXISTS memberships_select ON public.group_memberships;
CREATE POLICY memberships_select ON public.group_memberships
FOR SELECT
USING (
  auth.uid() = user_id
  OR public.is_group_admin(group_id, auth.uid())
  OR EXISTS (
    SELECT 1
    FROM public.groups g
    WHERE g.id = group_id
      AND g.owner_id = auth.uid()
  )
);

DROP POLICY IF EXISTS memberships_update ON public.group_memberships;
CREATE POLICY memberships_update ON public.group_memberships
FOR UPDATE
USING (
  public.is_group_admin(group_id, auth.uid())
  OR EXISTS (
    SELECT 1
    FROM public.groups g
    WHERE g.id = group_id
      AND g.owner_id = auth.uid()
  )
)
WITH CHECK (
  public.is_group_admin(group_id, auth.uid())
  OR EXISTS (
    SELECT 1
    FROM public.groups g
    WHERE g.id = group_id
      AND g.owner_id = auth.uid()
  )
);

DROP POLICY IF EXISTS memberships_delete ON public.group_memberships;
CREATE POLICY memberships_delete ON public.group_memberships
FOR DELETE
USING (
  auth.uid() = user_id
  OR public.is_group_admin(group_id, auth.uid())
  OR EXISTS (
    SELECT 1
    FROM public.groups g
    WHERE g.id = group_id
      AND g.owner_id = auth.uid()
  )
);

CREATE POLICY memberships_insert ON public.group_memberships
FOR INSERT
WITH CHECK (
  (
    auth.uid() = user_id
    AND EXISTS (
      SELECT 1
      FROM public.groups g
      WHERE g.id = group_id
        AND g.owner_id = auth.uid()
    )
  )
  OR public.is_group_admin(group_id, auth.uid())
);

DROP FUNCTION IF EXISTS public.get_my_groups();
CREATE OR REPLACE FUNCTION public.get_my_groups()
RETURNS TABLE (
  id uuid,
  owner_id uuid,
  name text,
  description text,
  invite_code text,
  role group_role,
  status membership_status,
  member_count int,
  created_at timestamptz
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    g.id,
    g.owner_id,
    g.name,
    g.description,
    g.invite_code,
    CASE
      WHEN g.owner_id = auth.uid() THEN 'owner'::group_role
      ELSE gm.role
    END AS role,
    CASE
      WHEN g.owner_id = auth.uid() THEN 'active'::membership_status
      ELSE gm.status
    END AS status,
    (
      SELECT COUNT(*)::int
      FROM public.group_memberships gm2
      WHERE gm2.group_id = g.id
        AND gm2.status = 'active'
    ) AS member_count,
    g.created_at
  FROM public.groups g
  LEFT JOIN public.group_memberships gm
    ON gm.group_id = g.id
   AND gm.user_id = auth.uid()
  WHERE g.owner_id = auth.uid()
     OR gm.status = 'active'
  ORDER BY g.created_at DESC;
$$;

CREATE OR REPLACE FUNCTION public.create_group_with_owner_membership(
  group_id_input uuid,
  group_name_input text
)
RETURNS TABLE (
  id uuid,
  owner_id uuid,
  name text,
  invite_code text,
  created_at timestamptz,
  role group_role,
  status membership_status
)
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

  IF group_name_input IS NULL OR btrim(group_name_input) = '' THEN
    RAISE EXCEPTION 'Group name is required.'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.groups (id, owner_id, name)
  VALUES (COALESCE(group_id_input, gen_random_uuid()), caller, btrim(group_name_input))
  RETURNING groups.id, groups.owner_id, groups.name, groups.invite_code, groups.created_at
  INTO id, owner_id, name, invite_code, created_at;

  INSERT INTO public.group_memberships (group_id, user_id, role, status, invited_by)
  VALUES (id, caller, 'owner', 'active', caller)
  ON CONFLICT (group_id, user_id) DO UPDATE
    SET role = 'owner',
        status = 'active',
        invited_by = EXCLUDED.invited_by;

  role := 'owner';
  status := 'active';
  RETURN NEXT;
END;
$$;

CREATE OR REPLACE FUNCTION public.leave_group(group_id_input uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  caller uuid := auth.uid();
  group_owner uuid;
  active_member_count int;
BEGIN
  IF caller IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.'
      USING ERRCODE = '28000';
  END IF;

  SELECT g.owner_id
  INTO group_owner
  FROM public.groups g
  WHERE g.id = group_id_input;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Group not found.'
      USING ERRCODE = '22023';
  END IF;

  IF group_owner = caller THEN
    SELECT COUNT(*)::int
    INTO active_member_count
    FROM public.group_memberships gm
    WHERE gm.group_id = group_id_input
      AND gm.status = 'active';

    IF COALESCE(active_member_count, 0) <= 1 THEN
      DELETE FROM public.groups g
      WHERE g.id = group_id_input
        AND g.owner_id = caller;
      RETURN;
    END IF;

    RAISE EXCEPTION 'Owner must transfer ownership before leaving.'
      USING ERRCODE = '22023';
  END IF;

  DELETE FROM public.group_memberships gm
  WHERE gm.group_id = group_id_input
    AND gm.user_id = caller;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Membership not found.'
      USING ERRCODE = '22023';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.transfer_group_ownership(group_id_input uuid, new_owner_input uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  caller uuid := auth.uid();
  current_owner uuid;
  new_owner_status membership_status;
BEGIN
  IF caller IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.'
      USING ERRCODE = '28000';
  END IF;

  SELECT g.owner_id
  INTO current_owner
  FROM public.groups g
  WHERE g.id = group_id_input
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Group not found.'
      USING ERRCODE = '22023';
  END IF;

  IF current_owner <> caller THEN
    RAISE EXCEPTION 'Only the current owner can transfer ownership.'
      USING ERRCODE = '42501';
  END IF;

  IF new_owner_input = caller THEN
    RAISE EXCEPTION 'Choose another active member as the new owner.'
      USING ERRCODE = '22023';
  END IF;

  SELECT gm.status
  INTO new_owner_status
  FROM public.group_memberships gm
  WHERE gm.group_id = group_id_input
    AND gm.user_id = new_owner_input
  FOR UPDATE;

  IF NOT FOUND OR new_owner_status <> 'active' THEN
    RAISE EXCEPTION 'New owner must be an active group member.'
      USING ERRCODE = '22023';
  END IF;

  UPDATE public.group_memberships gm
  SET role = 'owner', status = 'active'
  WHERE gm.group_id = group_id_input
    AND gm.user_id = new_owner_input;

  UPDATE public.group_memberships gm
  SET role = 'admin', status = 'active'
  WHERE gm.group_id = group_id_input
    AND gm.user_id = caller;

  UPDATE public.groups g
  SET owner_id = new_owner_input
  WHERE g.id = group_id_input;
END;
$$;

CREATE OR REPLACE FUNCTION public.join_group_by_code(invite_code_input text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  normalized_code text := upper(trim(invite_code_input));
  target_group public.groups%ROWTYPE;
  caller uuid := auth.uid();
  assigned_role group_role := 'member';
BEGIN
  IF caller IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.'
      USING ERRCODE = '28000';
  END IF;

  IF normalized_code IS NULL OR normalized_code = '' THEN
    RAISE EXCEPTION 'Invite code is required.'
      USING ERRCODE = '22023';
  END IF;

  SELECT * INTO target_group
  FROM public.groups
  WHERE invite_code = normalized_code;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid invite code.'
      USING ERRCODE = '22023';
  END IF;

  IF target_group.owner_id = caller THEN
    assigned_role := 'owner';
  END IF;

  INSERT INTO public.group_memberships (group_id, user_id, role, status, invited_by)
  VALUES (target_group.id, caller, assigned_role, 'active', target_group.owner_id)
  ON CONFLICT (group_id, user_id) DO UPDATE
    SET role = CASE
      WHEN target_group.owner_id = caller THEN 'owner'::group_role
      ELSE EXCLUDED.role
    END,
        status = 'active',
        invited_by = EXCLUDED.invited_by;

  RETURN target_group.id;
END;
$$;

INSERT INTO public.group_memberships (group_id, user_id, role, status, invited_by)
SELECT
  g.id,
  g.owner_id,
  'owner'::group_role,
  'active'::membership_status,
  g.owner_id
FROM public.groups g
ON CONFLICT (group_id, user_id) DO UPDATE
  SET role = 'owner',
      status = 'active',
      invited_by = EXCLUDED.invited_by;

GRANT EXECUTE ON FUNCTION public.get_my_groups() TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_group_with_owner_membership(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.leave_group(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.transfer_group_ownership(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_group_by_code(text) TO authenticated;

SELECT pg_notify('pgrst', 'reload schema');
