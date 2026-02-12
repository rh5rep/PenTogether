-- 003_views.sql
-- Reveal-safe feed access using masking view (Approach A).

CREATE OR REPLACE FUNCTION can_view_entry_metadata(entry_uuid uuid, viewer_uuid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  e entries%ROWTYPE;
  allowed boolean := false;
BEGIN
  SELECT * INTO e FROM entries WHERE id = entry_uuid;
  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF viewer_uuid IS NULL THEN
    RETURN false;
  END IF;

  IF is_blocked_pair(viewer_uuid, e.owner_id) THEN
    RETURN false;
  END IF;

  IF e.owner_id = viewer_uuid THEN
    RETURN true;
  END IF;

  CASE e.visibility
    WHEN 'private' THEN
      allowed := false;
    WHEN 'friends' THEN
      allowed := are_connected(e.owner_id, viewer_uuid);
    WHEN 'group' THEN
      allowed := EXISTS (
        SELECT 1
        FROM entry_targets et
        JOIN group_memberships gm ON gm.group_id = et.group_id
        WHERE et.entry_id = e.id
          AND gm.user_id = viewer_uuid
          AND gm.status = 'active'
      );
    WHEN 'public' THEN
      allowed := true;
  END CASE;

  RETURN allowed;
END;
$$;

CREATE OR REPLACE FUNCTION can_view_entry_content(entry_uuid uuid, viewer_uuid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  e entries%ROWTYPE;
BEGIN
  IF NOT can_view_entry_metadata(entry_uuid, viewer_uuid) THEN
    RETURN false;
  END IF;

  SELECT * INTO e FROM entries WHERE id = entry_uuid;
  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF e.owner_id = viewer_uuid THEN
    RETURN true;
  END IF;

  RETURN e.reveal_at IS NULL OR e.reveal_at <= now();
END;
$$;

CREATE OR REPLACE VIEW feed_entries_masked AS
SELECT
  e.id,
  e.owner_id,
  e.title,
  CASE
    WHEN can_view_entry_content(e.id, auth.uid()) THEN e.body_text
    ELSE NULL
  END AS body_text,
  e.visibility,
  e.reveal_at,
  e.created_at,
  e.updated_at,
  (e.owner_id = auth.uid() OR e.reveal_at IS NULL OR e.reveal_at <= now()) AS is_revealed,
  can_view_entry_content(e.id, auth.uid()) AS can_view_content
FROM entries e
WHERE can_view_entry_metadata(e.id, auth.uid());

CREATE OR REPLACE VIEW global_feed_entries AS
SELECT *
FROM feed_entries_masked
WHERE visibility = 'public'
  AND is_revealed = true;

CREATE OR REPLACE VIEW entry_attachments_allowed AS
SELECT ea.*
FROM entry_attachments ea
WHERE can_view_entry_content(ea.entry_id, auth.uid());

GRANT SELECT ON feed_entries_masked TO authenticated;
GRANT SELECT ON global_feed_entries TO authenticated;
GRANT SELECT ON entry_attachments_allowed TO authenticated;

-- Optional convenience RPC for paginated home feed.
CREATE OR REPLACE FUNCTION get_home_feed(limit_count int DEFAULT 20, offset_count int DEFAULT 0)
RETURNS SETOF feed_entries_masked
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT *
  FROM feed_entries_masked f
  WHERE (
    f.owner_id = auth.uid()
    OR f.visibility = 'friends'
    OR f.visibility = 'group'
  )
  ORDER BY f.created_at DESC
  LIMIT GREATEST(limit_count, 1)
  OFFSET GREATEST(offset_count, 0);
$$;

GRANT EXECUTE ON FUNCTION get_home_feed(int, int) TO authenticated;
GRANT EXECUTE ON FUNCTION can_view_entry_metadata(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION can_view_entry_content(uuid, uuid) TO authenticated;
