import SwiftUI

struct EntryCard: View {
    let entry: Entry
    var onTap: (() -> Void)?

    var body: some View {
        Button(action: { onTap?() }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(entry.title?.isEmpty == false ? entry.title! : "Untitled Entry")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                    Spacer()
                    Text(entry.visibility.title)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppTheme.accent.opacity(0.6))
                        .clipShape(Capsule())
                }

                if entry.canViewContent {
                    Text(entry.bodyText ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(3)
                } else {
                    Text(entry.revealLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.secondary)
                }

                HStack {
                    Text(entry.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !entry.isRevealed {
                        Label("Locked", systemImage: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondary)
                    }
                }
            }
            .padding(14)
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }
}
