# Pen Together

Pen Together is an iOS 17+ SwiftUI journaling and memory-sharing app with a Supabase backend.

## Implemented MVP Scope
- Auth (email + password)
- Private/friends/group/public entries
- Reveal scheduling (`reveal_at`) with DB-level masking
- Groups with invite code join flow
- Home feed, group feed, global public feed
- Scan physical pages with VisionKit
- Optional OCR with Vision
- Memories archive (date + calendar style) and PDF export
- Reminder + reveal local notifications
- Moderation actions (report, block)

## Repository Layout
- `/docs/spec.md` product spec
- `/docs/design.md` UX/system design
- `/supabase/migrations/001_init.sql`
- `/supabase/migrations/002_policies.sql`
- `/supabase/migrations/003_views.sql`
- `/supabase/migrations/004_storage.sql`
- `/supabase/migrations/005_rpc.sql`
- `/ios/JournalApp/` SwiftUI app source (MVVM)
- `/ios/JournalAppTests/` reveal/visibility tests

## Supabase Setup
1. Create a new Supabase project.
2. Run migrations in order:
   1. `001_init.sql`
   2. `002_policies.sql`
   3. `003_views.sql`
   4. `004_storage.sql`
   5. `005_rpc.sql`
   6. `006_public_schema_repair.sql`
   7. `007_group_membership_actions.sql`
3. In iOS target Info.plist, set:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`

## iOS Setup
1. Use iOS 17+ deployment target.
2. Include source under `/ios/JournalApp` in your iOS target.
3. Ensure Info.plist contains:
   - `CFBundleExecutable = $(EXECUTABLE_NAME)`
   - `NSCameraUsageDescription`
   - `NSPhotoLibraryUsageDescription`
4. Add asset `penapplogo` and app icon set.
5. Build and run on simulator or device.

### Existing `PenTogether` target (what runs now)
The current Xcode app target at `PenTogether.xcodeproj` now supports Supabase directly via `Info.plist`.
Set these keys in `/Users/rami/Documents/PenTogether/PenTogether/PenTogether/Info.plist`:
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SUPABASE_EMAIL` (optional dev auto-login)
- `SUPABASE_PASSWORD` (optional dev auto-login)

If URL/key are missing, the app stays local-only and still works.

## Security Model Notes
- RLS is enabled on all tables.
- Direct table reads for `entries` and `entry_attachments` are owner-only.
- Feed/content access is provided through secure reveal-aware view/functions.
- `feed_entries_masked` returns metadata immediately and masks body pre-reveal.
- `global_feed_entries` only returns revealed public entries.

## Time-Locked Reveal Approach
This implementation uses **Approach A**:
- secure reveal-aware SQL view (`feed_entries_masked`) and helper functions
- masked content before reveal
- full content only when owner or reveal condition passes

## Notes
- `/ios/JournalApp/Resources/Info.plist` includes sample placeholders.
- Existing `PenTogether.xcodeproj` in repo can still be used for the older target.
