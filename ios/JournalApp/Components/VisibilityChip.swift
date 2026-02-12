import SwiftUI

struct VisibilityChip: View {
    let visibility: Visibility
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(visibility.title)
                .font(.caption.weight(.semibold))
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(isSelected ? AppTheme.secondary : AppTheme.accent.opacity(0.4))
                .foregroundStyle(isSelected ? Color.white : AppTheme.primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Visibility \(visibility.title)")
    }
}
