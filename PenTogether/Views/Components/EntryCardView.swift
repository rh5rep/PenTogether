import SwiftUI

struct EntryCardView: View {
    let entry: Entry
    var postedBy: String? = nil
    var avatarURL: URL? = nil
    var onDelete: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    AvatarCircleView(avatarURL: avatarURL)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.title ?? "Untitled Entry")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        Text(postedBy.map { "\($0) • \(entry.visibility.displayName)" } ?? entry.visibility.displayName)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                Spacer()

                if let onDelete {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                    }
                }
            }

            if entry.isRevealed {
                Text(entry.body)
                    .font(.body)
                    .foregroundStyle(AppTheme.textPrimary)

                let mediaCount = entry.attachments.count + entry.scannedPages.count
                if mediaCount > 0 {
                    Text("Media attached: \(mediaCount)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            } else if let revealAt = entry.revealAt {
                SealedEntryView(entryTitle: entry.title ?? "Untitled Entry", revealDate: revealAt)
            }

            HStack {
                Text(entry.createdAt, format: .dateTime.month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)

                Spacer()

                if let revealAt = entry.revealAt {
                    Text("Reveals \(revealAt, format: .dateTime.month().day().hour().minute())")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .brandedCard()
    }
}

private struct AvatarCircleView: View {
    let avatarURL: URL?

    var body: some View {
        ZStack {
            if let avatarURL {
                AsyncImage(url: avatarURL) { phase in
                    switch phase {
                    case let .success(image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(AppTheme.secondary)
                    }
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AppTheme.secondary)
            }
        }
        .frame(width: 30, height: 30)
        .clipShape(Circle())
    }
}
