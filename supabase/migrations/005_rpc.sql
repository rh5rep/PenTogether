-- 005_rpc.sql
-- RPC helpers used by iOS client.

CREATE OR REPLACE FUNCTION get_my_groups()
RETURNS TABLE (
  id uuid,
  name text,
  description text,
  invite_code text,
  role group_role,
  member_count int,
  created_at timestamptz
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    g.id,
    g.name,
    g.description,
    g.invite_code,
    gm.role,
    (
      SELECT COUNT(*)::int
      FROM group_memberships gm2
      WHERE gm2.group_id = g.id
        AND gm2.status = 'active'
    ) AS member_count,
    g.created_at
  FROM groups g
  JOIN group_memberships gm ON gm.group_id = g.id
  WHERE gm.user_id = auth.uid()
    AND gm.status = 'active'
  ORDER BY g.created_at DESC;
$$;

CREATE OR REPLACE FUNCTION get_group_feed(group_uuid uuid, limit_count int DEFAULT 20, offset_count int DEFAULT 0)
RETURNS SETOF feed_entries_masked
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT f.*
  FROM feed_entries_masked f
  JOIN entry_targets et ON et.entry_id = f.id
  WHERE et.group_id = group_uuid
    AND is_group_member(group_uuid, auth.uid())
  ORDER BY f.created_at DESC
  LIMIT GREATEST(limit_count, 1)
  OFFSET GREATEST(offset_count, 0);
$$;

CREATE OR REPLACE FUNCTION join_group_by_code(invite_code_input text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  normalized_code text := upper(trim(invite_code_input));
  target_group groups%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.'
      USING ERRCODE = '28000';
  END IF;

  IF normalized_code IS NULL OR normalized_code = '' THEN
    RAISE EXCEPTION 'Invite code is required.'
      USING ERRCODE = '22023';
  END IF;

  SELECT *
  INTO target_group
  FROM groups
  WHERE invite_code = normalized_code;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid invite code.'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO group_memberships (group_id, user_id, role, status, invited_by)
  VALUES (target_group.id, auth.uid(), 'member', 'active', target_group.owner_id)
  ON CONFLICT (group_id, user_id) DO UPDATE
    SET status = 'active',
        invited_by = EXCLUDED.invited_by;

  RETURN target_group.id;
END;
$$;

GRANT EXECUTE ON FUNCTION get_my_groups() TO authenticated;
GRANT EXECUTE ON FUNCTION get_group_feed(uuid, int, int) TO authenticated;
GRANT EXECUTE ON FUNCTION join_group_by_code(text) TO authenticated;
