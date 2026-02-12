-- 009_storage_profiles_realtime.sql
-- Adds storage buckets/policies, profile visibility tuning, and realtime publication setup.

INSERT INTO storage.buckets (id, name, public)
VALUES ('entry-media', 'entry-media', false)
ON CONFLICT (id) DO UPDATE
SET public = EXCLUDED.public;

INSERT INTO storage.buckets (id, name, public)
VALUES ('profile-avatars', 'profile-avatars', true)
ON CONFLICT (id) DO UPDATE
SET public = EXCLUDED.public;

DROP POLICY IF EXISTS entry_media_insert ON storage.objects;
CREATE POLICY entry_media_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'entry-media'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS entry_media_update ON storage.objects;
CREATE POLICY entry_media_update ON storage.objects
FOR UPDATE TO authenticated
USING (
  bucket_id = 'entry-media'
  AND (storage.foldername(name))[1] = auth.uid()::text
)
WITH CHECK (
  bucket_id = 'entry-media'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS entry_media_delete ON storage.objects;
CREATE POLICY entry_media_delete ON storage.objects
FOR DELETE TO authenticated
USING (
  bucket_id = 'entry-media'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS entry_media_select ON storage.objects;
CREATE POLICY entry_media_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id = 'entry-media'
  AND EXISTS (
    SELECT 1
    FROM public.entry_attachments ea
    JOIN public.entries e ON e.id = ea.entry_id
    WHERE ea.storage_path = storage.objects.name
      AND public.can_view_entry_content(e.id, auth.uid())
  )
);

DROP POLICY IF EXISTS avatar_public_read ON storage.objects;
CREATE POLICY avatar_public_read ON storage.objects
FOR SELECT TO authenticated
USING (bucket_id = 'profile-avatars');

DROP POLICY IF EXISTS avatar_insert_self ON storage.objects;
CREATE POLICY avatar_insert_self ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS avatar_update_self ON storage.objects;
CREATE POLICY avatar_update_self ON storage.objects
FOR UPDATE TO authenticated
USING (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = auth.uid()::text
)
WITH CHECK (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS avatar_delete_self ON storage.objects;
CREATE POLICY avatar_delete_self ON storage.objects
FOR DELETE TO authenticated
USING (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS attachments_owner_select ON public.entry_attachments;
CREATE POLICY attachments_owner_select ON public.entry_attachments
FOR SELECT
USING (
  owner_id = auth.uid()
  OR EXISTS (
    SELECT 1
    FROM public.entries e
    WHERE e.id = entry_attachments.entry_id
      AND public.can_view_entry_content(e.id, auth.uid())
  )
);

DROP POLICY IF EXISTS profiles_select ON public.profiles;
CREATE POLICY profiles_select ON public.profiles
FOR SELECT
USING (
  auth.uid() = user_id
  OR public.are_connected(auth.uid(), user_id)
  OR EXISTS (
    SELECT 1
    FROM public.entries e
    WHERE e.owner_id = profiles.user_id
      AND e.visibility = 'public'
      AND (e.reveal_at IS NULL OR e.reveal_at <= now())
  )
);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'entries'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.entries;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'groups'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.groups;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'group_memberships'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.group_memberships;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'entry_attachments'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.entry_attachments;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'profiles'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.profiles;
  END IF;
END $$;

SELECT pg_notify('pgrst', 'reload schema');
