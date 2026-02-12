# Pen Together Product Spec

## 1) Product Vision
Pen Together is an iOS-first journaling and memory-sharing app where users can write or scan entries, share selectively (private, friends, groups, global), and optionally time-lock content with reveal scheduling.

## 2) Personas
- Private Reflector: Journals daily, wants privacy and a personal archive.
- Family Connector: Shares updates only with close family and small invite-only groups.
- Creative Sharer: Posts selected entries publicly to the global feed.
- Memory Keeper: Revisits old entries by calendar/date and exports archives.

## 3) Primary Journeys
1. New user onboarding:
- Sign up/login
- Complete interactive tutorial
- Create first entry
- Pick visibility
- Optionally set reveal time
- Open Memories

2. Daily journaling:
- Open Create
- Write text and/or scan document
- Attach photos/scans
- Save and share

3. Group sharing:
- Create group
- Invite members via code
- Post to group feed

4. Public discovery:
- Browse global feed
- Report/block harmful users

5. Memory review:
- Browse memories by list/calendar
- Export date range to PDF

## 4) Information Architecture / Screen Map
- Auth
  - Sign in / Sign up
- Onboarding Tutorial (coach marks overlay)
- Main Tabs
  - Home Feed (friends + groups + own + global access)
  - Groups
  - Create Entry (center tab CTA)
  - Memories
  - Settings
  - Global Feed (from Home shortcut / dedicated screen)
    - Group list
    - Group detail feed
    - Join by invite code
  - Memories
    - List by date
    - Calendar picker
    - Export range

## 5) User Stories + Acceptance Criteria

### Authentication
- As a user, I can create an account and sign in.
- AC:
  - Valid credentials create session and profile.
  - Session persists across restarts.

### Entry Creation
- As a user, I can create text entries and attach photos/scans.
- AC:
  - Entry saves with title/body/visibility/reveal_at.
  - Photo and scan uploads create attachment rows.

### Sharing Visibility
- As a user, I can choose private/friends/group/public visibility.
- AC:
  - Private is visible only to owner.
  - Friends is visible to connected users.
  - Group requires group target.
  - Public appears in global feed once revealed.

### Reveal Scheduling
- As a user, I can schedule reveal time.
- AC:
  - Owner always sees full content.
  - Eligible viewers see placeholder when unrevealed.
  - Full content appears at/after reveal_at.

### Groups
- As a user, I can create groups and invite others.
- AC:
  - Group owner can generate invite code.
  - Invitee can join with code.
  - Group feed only for active members.

### Memories
- As a user, I can browse past entries by date and calendar.
- AC:
  - Memories list filters by date.
  - Calendar selection refreshes entries.
  - Export range creates PDF and share sheet.

### Notifications
- As a user, I can set reminder schedule.
- AC:
  - Daily/weekly reminders schedule local notifications.
  - Reveal notifications trigger for owner at reveal_at.

### Moderation
- As a user, I can report entries and block users.
- AC:
  - Report persists with reason.
  - Blocked users’ entries are hidden from all feeds.

## 6) MVP Scope
Included in MVP:
- Auth
- Profiles
- Entry creation + attachments + scan + basic OCR
- Visibility + reveal logic
- Groups + join by code
- Home/group/global feeds
- Memories + PDF export
- Local notifications
- Report/block

Deferred:
- Comments
- Rich text editing
- Push notification backend fanout
- Advanced moderation workflows
