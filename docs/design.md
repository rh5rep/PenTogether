# Pen Together UX / UI Design

## 1) Visual Direction
- Style: calm, minimal, contemporary journaling UI.
- Theme: cool purples + blues with soft cards.
- Motion: subtle transitions and onboarding highlights.

## 2) Design Tokens

### Colors
- `primary`: `#4C2F6F`
- `secondary`: `#52489F`
- `accent`: `#C1B7D3`
- `background`: `#BAE5EE`
- `neutral`: `#C0C0C0`

### Typography
- Title XL: 34 semibold
- Title L: 28 semibold
- Section: 20 semibold
- Body: 17 regular
- Caption: 13 regular

### Spacing
- `xs`: 4
- `sm`: 8
- `md`: 12
- `lg`: 16
- `xl`: 24

### Radius
- Small: 10
- Card: 14
- Modal: 18

### Elevation
- Card shadow: y=2, blur=8, opacity=0.08

## 3) Core Components
- AppHeader (logo + screen subtitle)
- VisibilityChip (private/friends/group/public)
- EntryCard (normal + locked states)
- PrimaryButton
- BrandedTextField
- FeedList (lazy, paginated)
- EmptyState
- CoachMarkOverlay

## 4) Screen-by-Screen Wireframe Notes

### Auth
- Logo at top
- Email/password fields
- CTA buttons: Sign In / Sign Up

### Home Feed
- AppHeader
- Segment control: Home / Groups / Mine
- Top-right shortcut to Global feed
- Entry cards with reveal placeholders if locked

### Create Entry
- Title + body
- Visibility selector chips
- Group selector when visibility=group
- Reveal datetime toggle
- Photo + Scan buttons
- Save CTA with public-post warning confirmation

### Groups
- Group list cards
- Create group form
- Join by invite code field
- Group detail feed

### Global Feed
- Public entries only
- Report and block actions per entry

### Memories
- Calendar picker on top
- Date-filtered entries list
- Export range controls + PDF export action

### Settings
- Notification schedule (daily/weekly + time)
- Quiet hours
- Privacy defaults
- Account card with login status + sign out

## 5) Onboarding Tutorial

### Step definitions
1. Welcome:
- Trigger: first app open after auth.
- Focus: Home tab.
- Message: Explain private-by-default journaling.

2. Create Entry:
- Trigger: user navigates to Create.
- Focus: body field.
- Message: “Write your first entry.”

3. Visibility:
- Trigger: text entered.
- Focus: visibility chips.
- Message: “Choose who can see this.”

4. Reveal Time:
- Trigger: visibility selected.
- Focus: reveal toggle.
- Message: “Set a delayed reveal if you want.”

5. Memories:
- Trigger: first entry saved.
- Focus: Memories tab.
- Message: “Find your entries by date and export.”

### Tutorial behavior
- Saved in local persistent flag.
- Dismissible and restartable in Settings.
- VoiceOver labels for all coach marks.

## 6) Accessibility
- Dynamic Type enabled on all text.
- High contrast for chips/buttons.
- VoiceOver labels on action icons.
- Tap targets >= 44x44.
