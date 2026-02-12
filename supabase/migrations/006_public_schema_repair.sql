-- 006_public_schema_repair.sql
-- Purpose:
-- 1) Repair/initialize the public schema expected by the iOS client.
-- 2) Provide safe RLS defaults for entries, groups, memberships, and feed access.
-- 3) Rebuild feed views + RPC helpers used by the app.
-- 4) Force PostgREST schema cache reload at the end.

create extension if not exists pgcrypto;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'entry_visibility') THEN
    CREATE TYPE entry_visibility AS ENUM ('private', 'friends', 'group', 'public');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'group_role') THEN
    CREATE TYPE group_role AS ENUM ('owner', 'admin', 'member');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'membership_status') THEN
    CREATE TYPE membership_status AS ENUM ('invited', 'active');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'attachment_type') THEN
    CREATE TYPE attachment_type AS ENUM ('photo', 'scan');
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username text UNIQUE,
  display_name text,
  avatar_path text,
  bio text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.connections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  connected_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, connected_user_id),
  CHECK (user_id <> connected_user_id)
);

CREATE TABLE IF NOT EXISTS public.groups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name text NOT NULL,
  description text,
  invite_code text NOT NULL UNIQUE DEFAULT upper(substr(md5(gen_random_uuid()::text), 1, 10)),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.group_memberships (
  group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role group_role NOT NULL DEFAULT 'member',
  status membership_status NOT NULL DEFAULT 'invited',
  invited_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (group_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text,
  body_text text,
  visibility entry_visibility NOT NULL,
  reveal_at timestamptz,
  allow_comments boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.entry_targets (
  entry_id uuid NOT NULL REFERENCES public.entries(id) ON DELETE CASCADE,
  group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (entry_id, group_id)
);

CREATE TABLE IF NOT EXISTS public.entry_attachments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entry_id uuid NOT NULL REFERENCES public.entries(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  storage_path text NOT NULL UNIQUE,
  type attachment_type NOT NULL,
  extracted_text text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  entry_id uuid NOT NULL REFERENCES public.entries(id) ON DELETE CASCADE,
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (blocker_id, blocked_user_id),
  CHECK (blocker_id <> blocked_user_id)
);

CREATE TABLE IF NOT EXISTS public.notification_settings (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  enabled boolean NOT NULL DEFAULT true,
  reminder_days int[] NOT NULL DEFAULT ARRAY[1,2,3,4,5,6,7],
  reminder_time time NOT NULL DEFAULT '20:00',
  quiet_start time,
  quiet_end time,
  timezone text NOT NULL DEFAULT 'UTC',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS profiles_set_updated_at ON public.profiles;
CREATE TRIGGER profiles_set_updated_at
BEFORE UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS groups_set_updated_at ON public.groups;
CREATE TRIGGER groups_set_updated_at
BEFORE UPDATE ON public.groups
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS entries_set_updated_at ON public.entries;
CREATE TRIGGER entries_set_updated_at
BEFORE UPDATE ON public.entries
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS notification_settings_set_updated_at ON public.notification_settings;
CREATE TRIGGER notification_settings_set_updated_at
BEFORE UPDATE ON public.notification_settings
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX IF NOT EXISTS idx_connections_user_id ON public.connections(user_id);
CREATE INDEX IF NOT EXISTS idx_connections_connected_user_id ON public.connections(connected_user_id);
CREATE INDEX IF NOT EXISTS idx_groups_owner_id ON public.groups(owner_id);
CREATE INDEX IF NOT EXISTS idx_group_memberships_user_id ON public.group_memberships(user_id);
CREATE INDEX IF NOT EXISTS idx_group_memberships_group_status ON public.group_memberships(group_id, status);
CREATE INDEX IF NOT EXISTS idx_entries_owner_id_created_at ON public.entries(owner_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_entries_visibility_reveal_created ON public.entries(visibility, reveal_at, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_entry_targets_group_id ON public.entry_targets(group_id);
CREATE INDEX IF NOT EXISTS idx_entry_attachments_entry_id ON public.entry_attachments(entry_id);
CREATE INDEX IF NOT EXISTS idx_reports_entry_id ON public.reports(entry_id);
CREATE INDEX IF NOT EXISTS idx_blocks_blocker_id ON public.blocks(blocker_id);
CREATE INDEX IF NOT EXISTS idx_blocks_blocked_user_id ON public.blocks(blocked_user_id);

CREATE OR REPLACE FUNCTION public.are_connected(user_a uuid, user_b uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.connections c
    WHERE (c.user_id = user_a AND c.connected_user_id = user_b)
       OR (c.user_id = user_b AND c.connected_user_id = user_a)
  );
$$;

CREATE OR REPLACE FUNCTION public.is_group_member(group_uuid uuid, member_uuid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.group_memberships gm
    WHERE gm.group_id = group_uuid
      AND gm.user_id = member_uuid
      AND gm.status = 'active'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_group_admin(group_uuid uuid, member_uuid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.group_memberships gm
    WHERE gm.group_id = group_uuid
      AND gm.user_id = member_uuid
      AND gm.status = 'active'
      AND gm.role IN ('owner', 'admin')
  );
$$;

CREATE OR REPLACE FUNCTION public.is_blocked_pair(viewer uuid, owner_uuid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.blocks b
    WHERE (b.blocker_id = viewer AND b.blocked_user_id = owner_uuid)
       OR (b.blocker_id = owner_uuid AND b.blocked_user_id = viewer)
  );
$$;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.connections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.entry_targets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.entry_attachments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.blocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS profiles_select ON public.profiles;
CREATE POLICY profiles_select ON public.profiles
FOR SELECT
USING (auth.uid() = user_id OR public.are_connected(auth.uid(), user_id));

DROP POLICY IF EXISTS profiles_insert ON public.profiles;
CREATE POLICY profiles_insert ON public.profiles
FOR INSERT
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS profiles_update ON public.profiles;
CREATE POLICY profiles_update ON public.profiles
FOR UPDATE
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS connections_select ON public.connections;
CREATE POLICY connections_select ON public.connections
FOR SELECT
USING (auth.uid() IN (user_id, connected_user_id));

DROP POLICY IF EXISTS connections_insert ON public.connections;
CREATE POLICY connections_insert ON public.connections
FOR INSERT
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS connections_delete ON public.connections;
CREATE POLICY connections_delete ON public.connections
FOR DELETE
USING (auth.uid() IN (user_id, connected_user_id));

DROP POLICY IF EXISTS groups_select ON public.groups;
CREATE POLICY groups_select ON public.groups
FOR SELECT
USING (public.is_group_member(id, auth.uid()));

DROP POLICY IF EXISTS groups_insert ON public.groups;
CREATE POLICY groups_insert ON public.groups
FOR INSERT
WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS groups_update ON public.groups;
CREATE POLICY groups_update ON public.groups
FOR UPDATE
USING (public.is_group_admin(id, auth.uid()))
WITH CHECK (public.is_group_admin(id, auth.uid()));

DROP POLICY IF EXISTS groups_delete ON public.groups;
CREATE POLICY groups_delete ON public.groups
FOR DELETE
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS memberships_select ON public.group_memberships;
CREATE POLICY memberships_select ON public.group_memberships
FOR SELECT
USING (auth.uid() = user_id OR public.is_group_admin(group_id, auth.uid()));

DROP POLICY IF EXISTS memberships_insert ON public.group_memberships;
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

DROP POLICY IF EXISTS memberships_update ON public.group_memberships;
CREATE POLICY memberships_update ON public.group_memberships
FOR UPDATE
USING (public.is_group_admin(group_id, auth.uid()))
WITH CHECK (public.is_group_admin(group_id, auth.uid()));

DROP POLICY IF EXISTS memberships_delete ON public.group_memberships;
CREATE POLICY memberships_delete ON public.group_memberships
FOR DELETE
USING (auth.uid() = user_id OR public.is_group_admin(group_id, auth.uid()));

DROP POLICY IF EXISTS entries_owner_select ON public.entries;
CREATE POLICY entries_owner_select ON public.entries
FOR SELECT
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS entries_owner_insert ON public.entries;
CREATE POLICY entries_owner_insert ON public.entries
FOR INSERT
WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS entries_owner_update ON public.entries;
CREATE POLICY entries_owner_update ON public.entries
FOR UPDATE
USING (owner_id = auth.uid())
WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS entries_owner_delete ON public.entries;
CREATE POLICY entries_owner_delete ON public.entries
FOR DELETE
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS entry_targets_owner_all ON public.entry_targets;
CREATE POLICY entry_targets_owner_all ON public.entry_targets
FOR ALL
USING (
  EXISTS (
    SELECT 1
    FROM public.entries e
    WHERE e.id = entry_targets.entry_id
      AND e.owner_id = auth.uid()
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.entries e
    WHERE e.id = entry_targets.entry_id
      AND e.owner_id = auth.uid()
  )
);

DROP POLICY IF EXISTS attachments_owner_select ON public.entry_attachments;
CREATE POLICY attachments_owner_select ON public.entry_attachments
FOR SELECT
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS attachments_owner_insert ON public.entry_attachments;
CREATE POLICY attachments_owner_insert ON public.entry_attachments
FOR INSERT
WITH CHECK (
  owner_id = auth.uid()
  AND EXISTS (
    SELECT 1
    FROM public.entries e
    WHERE e.id = entry_attachments.entry_id
      AND e.owner_id = auth.uid()
  )
);

DROP POLICY IF EXISTS attachments_owner_delete ON public.entry_attachments;
CREATE POLICY attachments_owner_delete ON public.entry_attachments
FOR DELETE
USING (owner_id = auth.uid());

DROP POLICY IF EXISTS reports_insert ON public.reports;
CREATE POLICY reports_insert ON public.reports
FOR INSERT
WITH CHECK (reporter_id = auth.uid());

DROP POLICY IF EXISTS reports_select_self ON public.reports;
CREATE POLICY reports_select_self ON public.reports
FOR SELECT
USING (reporter_id = auth.uid());

DROP POLICY IF EXISTS blocks_all_self ON public.blocks;
CREATE POLICY blocks_all_self ON public.blocks
FOR ALL
USING (blocker_id = auth.uid())
WITH CHECK (blocker_id = auth.uid());

DROP POLICY IF EXISTS notification_settings_all_self ON public.notification_settings;
CREATE POLICY notification_settings_all_self ON public.notification_settings
FOR ALL
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.can_view_entry_metadata(entry_uuid uuid, viewer_uuid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  e public.entries%ROWTYPE;
  allowed boolean := false;
BEGIN
  SELECT * INTO e FROM public.entries WHERE id = entry_uuid;
  IF NOT FOUND OR viewer_uuid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_blocked_pair(viewer_uuid, e.owner_id) THEN
    RETURN false;
  END IF;

  IF e.owner_id = viewer_uuid THEN
    RETURN true;
  END IF;

  CASE e.visibility
    WHEN 'private' THEN
      allowed := false;
    WHEN 'friends' THEN
      allowed := public.are_connected(e.owner_id, viewer_uuid);
    WHEN 'group' THEN
      allowed := EXISTS (
        SELECT 1
        FROM public.entry_targets et
        JOIN public.group_memberships gm ON gm.group_id = et.group_id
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

CREATE OR REPLACE FUNCTION public.can_view_entry_content(entry_uuid uuid, viewer_uuid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  e public.entries%ROWTYPE;
BEGIN
  IF NOT public.can_view_entry_metadata(entry_uuid, viewer_uuid) THEN
    RETURN false;
  END IF;

  SELECT * INTO e FROM public.entries WHERE id = entry_uuid;
  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF e.owner_id = viewer_uuid THEN
    RETURN true;
  END IF;

  RETURN e.reveal_at IS NULL OR e.reveal_at <= now();
END;
$$;

CREATE OR REPLACE VIEW public.feed_entries_masked AS
SELECT
  e.id,
  e.owner_id,
  e.title,
  CASE WHEN public.can_view_entry_content(e.id, auth.uid()) THEN e.body_text ELSE NULL END AS body_text,
  e.visibility,
  e.reveal_at,
  e.created_at,
  e.updated_at,
  (e.owner_id = auth.uid() OR e.reveal_at IS NULL OR e.reveal_at <= now()) AS is_revealed,
  public.can_view_entry_content(e.id, auth.uid()) AS can_view_content
FROM public.entries e
WHERE public.can_view_entry_metadata(e.id, auth.uid());

CREATE OR REPLACE VIEW public.global_feed_entries AS
SELECT *
FROM public.feed_entries_masked
WHERE visibility = 'public'
  AND is_revealed = true;

CREATE OR REPLACE FUNCTION public.get_my_groups()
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
      FROM public.group_memberships gm2
      WHERE gm2.group_id = g.id
        AND gm2.status = 'active'
    ) AS member_count,
    g.created_at
  FROM public.groups g
  JOIN public.group_memberships gm ON gm.group_id = g.id
  WHERE gm.user_id = auth.uid()
    AND gm.status = 'active'
  ORDER BY g.created_at DESC;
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
BEGIN
  IF auth.uid() IS NULL THEN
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

  INSERT INTO public.group_memberships (group_id, user_id, role, status, invited_by)
  VALUES (target_group.id, auth.uid(), 'member', 'active', target_group.owner_id)
  ON CONFLICT (group_id, user_id) DO UPDATE
    SET status = 'active',
        invited_by = EXCLUDED.invited_by;

  RETURN target_group.id;
END;
$$;

GRANT SELECT ON public.feed_entries_masked TO authenticated;
GRANT SELECT ON public.global_feed_entries TO authenticated;
GRANT EXECUTE ON FUNCTION public.are_connected(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_group_member(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_group_admin(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_view_entry_metadata(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_view_entry_content(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_groups() TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_group_by_code(text) TO authenticated;

-- Refresh PostgREST schema cache in Supabase.
SELECT pg_notify('pgrst', 'reload schema');
