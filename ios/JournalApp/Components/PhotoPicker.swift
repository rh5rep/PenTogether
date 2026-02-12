import PhotosUI
import SwiftUI

struct PhotoPickerButton: View {
    @Binding var selectedItems: [PhotosPickerItem]

    var body: some View {
        PhotosPicker(selection: $selectedItems, maxSelectionCount: 6, matching: .images) {
            Label("Add Photo", systemImage: "photo.on.rectangle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.secondary)
        }
    }
}
