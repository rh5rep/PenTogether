import SwiftUI

struct SealedEntryView: View {
    let entryTitle: String
    let revealDate: Date

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.circle.fill")
                .font(.title3)
                .foregroundStyle(AppTheme.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(entryTitle)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.primary)
                Text("Sealed until \(revealDate, format: .dateTime.month().day().hour().minute())")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()
        }
        .padding(12)
        .background(AppTheme.accent.opacity(0.38))
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                .stroke(AppTheme.fieldBorder, lineWidth: 1)
        )
    }
}
