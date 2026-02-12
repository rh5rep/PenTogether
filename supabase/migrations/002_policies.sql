-- 002_policies.sql
-- RLS and base authorization rules.

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE connections ENABLE ROW LEVEL SECURITY;
ALTER TABLE groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE group_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE entry_targets ENABLE ROW LEVEL SECURITY;
ALTER TABLE entry_attachments ENABLE ROW LEVEL SECURITY;
ALTER TABLE reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE blocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_settings ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION are_connected(user_a uuid, user_b uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM connections c
    WHERE (c.user_id = user_a AND c.connected_user_id = user_b)
       OR (c.user_id = user_b AND c.connected_user_id = user_a)
  );
$$;

CREATE OR REPLACE FUNCTION is_group_member(group_uuid uuid, member_uuid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM group_memberships gm
    WHERE gm.group_id = group_uuid
      AND gm.user_id = member_uuid
      AND gm.status = 'active'
  );
$$;

CREATE OR REPLACE FUNCTION is_group_admin(group_uuid uuid, member_uuid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM group_memberships gm
    WHERE gm.group_id = group_uuid
      AND gm.user_id = member_uuid
      AND gm.status = 'active'
      AND gm.role IN ('owner', 'admin')
  );
$$;

CREATE OR REPLACE FUNCTION is_blocked_pair(viewer uuid, owner_uuid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM blocks b
    WHERE (b.blocker_id = viewer AND b.blocked_user_id = owner_uuid)
       OR (b.blocker_id = owner_uuid AND b.blocked_user_id = viewer)
  );
$$;

-- Profiles
DROP POLICY IF EXISTS profiles_select ON profiles;
CREATE POLICY profiles_select ON profiles
FOR SELECT
USING (auth.uid() = user_id OR are_connected(auth.uid(), user_id));

DROP POLICY IF EXISTS profiles_insert ON profiles;
CREATE POLICY profiles_insert ON profiles
FOR INSERT
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS profiles_update ON profiles;
CREATE POLICY profiles_update ON profiles
FOR UPDATE
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

-- Connections
DROP POLICY IF EXISTS connections_select ON connections;
CREATE POLICY connections_select ON connections
FOR SELECT
USING (auth.uid() IN (user_id, connected_user_id));

DROP POLICY IF EXISTS connections_insert ON connections;
CREATE POLICY connections_insert ON connections
FOR INSERT
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS connections_delete ON connections;
CREATE POLICY connections_delete ON connections
FOR DELETE
USING (auth.uid() IN (user_id, connected_user_id));

-- Groups
DROP POLICY IF EXISTS groups_select ON groups;
CREATE POLICY groups_select ON groups
FOR SELECT
USING (is_group_member(id, auth.uid()));

DROP POLICY IF EXISTS groups_insert ON groups;
CREATE POLICY groups_insert ON groups
FOR INSERT
WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS groups_update ON groups;
CREATE POLICY groups_update ON groups
FOR UPDATE
USING (is_group_admin(id, auth.uid()))
WITH CHECK (is_group_admin(id, auth.uid()));

DROP POLICY IF EXISTS groups_delete ON groups;
CREATE POLICY groups_delete ON groups
FOR DELETE
USING (owner_id = auth.uid());

-- Memberships
DROP POLICY IF EXISTS memberships_select ON group_memberships;
CREATE POLICY memberships_select ON group_memberships
FOR SELECT
USING (auth.uid() = user_id OR is_group_admin(group_id, auth.uid()));

DROP POLICY IF EXISTS memberships_insert ON group_memberships;
CREATE POLICY memberships_insert ON group_memberships
FOR INSERT
WITH CHECK (
  auth.uid() = user_id
  OR is_group_admin(group_id, auth.uid())
);

DROP POLICY IF EXISTS memberships_update ON group_memberships;
CREATE POLICY memberships_update ON group_memberships
FOR UPDATE
USING (auth.uid() = user_id OR is_group_admin(group_id, auth.uid()))
WITH CHECK (auth.uid() = user_id OR is_group_admin(group_id, auth.uid()));

DROP POLICY IF EXISTS memberships_delete ON group_memberships;
CREATE POLICY memberships_delete ON group_memberships
FOR DELETE
USING (auth.uid() = user_id OR is_group_admin(group_id, auth.uid()));

-- Entries (owner-only direct table access)
DROP POLICY IF EXISTS entries_owner_select ON entries;
CREATE POLICY entries_owner_select ON entries
FOR SELECT
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS entries_owner_insert ON entries;
CREATE POLICY entries_owner_insert ON entries
FOR INSERT
WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS entries_owner_update ON entries;
CREATE POLICY entries_owner_update ON entries
FOR UPDATE
USING (owner_id = auth.uid())
WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS entries_owner_delete ON entries;
CREATE POLICY entries_owner_delete ON entries
FOR DELETE
USING (owner_id = auth.uid());

-- Entry targets (owner-only)
DROP POLICY IF EXISTS entry_targets_owner_all ON entry_targets;
CREATE POLICY entry_targets_owner_all ON entry_targets
FOR ALL
USING (
  EXISTS (
    SELECT 1 FROM entries e
    WHERE e.id = entry_targets.entry_id
      AND e.owner_id = auth.uid()
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM entries e
    WHERE e.id = entry_targets.entry_id
      AND e.owner_id = auth.uid()
  )
);

-- Entry attachments (owner-only direct access)
DROP POLICY IF EXISTS attachments_owner_select ON entry_attachments;
CREATE POLICY attachments_owner_select ON entry_attachments
FOR SELECT
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS attachments_owner_insert ON entry_attachments;
CREATE POLICY attachments_owner_insert ON entry_attachments
FOR INSERT
WITH CHECK (
  owner_id = auth.uid()
  AND EXISTS (
    SELECT 1 FROM entries e
    WHERE e.id = entry_attachments.entry_id
      AND e.owner_id = auth.uid()
  )
);

DROP POLICY IF EXISTS attachments_owner_delete ON entry_attachments;
CREATE POLICY attachments_owner_delete ON entry_attachments
FOR DELETE
USING (owner_id = auth.uid());

-- Moderation
DROP POLICY IF EXISTS reports_insert ON reports;
CREATE POLICY reports_insert ON reports
FOR INSERT
WITH CHECK (reporter_id = auth.uid());

DROP POLICY IF EXISTS reports_select_self ON reports;
CREATE POLICY reports_select_self ON reports
FOR SELECT
USING (reporter_id = auth.uid());

DROP POLICY IF EXISTS blocks_all_self ON blocks;
CREATE POLICY blocks_all_self ON blocks
FOR ALL
USING (blocker_id = auth.uid())
WITH CHECK (blocker_id = auth.uid());

-- Notification settings
DROP POLICY IF EXISTS notification_settings_all_self ON notification_settings;
CREATE POLICY notification_settings_all_self ON notification_settings
FOR ALL
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());
