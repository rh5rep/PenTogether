-- 004_storage.sql
-- Private storage bucket and attachment-safe policies.

INSERT INTO storage.buckets (id, name, public)
VALUES ('entry-media', 'entry-media', false)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

CREATE OR REPLACE FUNCTION can_access_attachment_path(path text, viewer_uuid uuid DEFAULT auth.uid())
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM entry_attachments ea
    WHERE ea.storage_path = path
      AND can_view_entry_content(ea.entry_id, viewer_uuid)
  );
$$;

-- Upload by owner only. Expected path format: {owner_uuid}/{entry_uuid}/{filename}
DROP POLICY IF EXISTS storage_entry_media_insert ON storage.objects;
CREATE POLICY storage_entry_media_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'entry-media'
  AND split_part(name, '/', 1) = auth.uid()::text
);

-- Read only when attachment permission is valid.
DROP POLICY IF EXISTS storage_entry_media_select ON storage.objects;
CREATE POLICY storage_entry_media_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id = 'entry-media'
  AND can_access_attachment_path(name, auth.uid())
);

DROP POLICY IF EXISTS storage_entry_media_update ON storage.objects;
CREATE POLICY storage_entry_media_update ON storage.objects
FOR UPDATE TO authenticated
USING (
  bucket_id = 'entry-media'
  AND split_part(name, '/', 1) = auth.uid()::text
)
WITH CHECK (
  bucket_id = 'entry-media'
  AND split_part(name, '/', 1) = auth.uid()::text
);

DROP POLICY IF EXISTS storage_entry_media_delete ON storage.objects;
CREATE POLICY storage_entry_media_delete ON storage.objects
FOR DELETE TO authenticated
USING (
  bucket_id = 'entry-media'
  AND split_part(name, '/', 1) = auth.uid()::text
);

GRANT EXECUTE ON FUNCTION can_access_attachment_path(text, uuid) TO authenticated;
