import PhotosUI
import SwiftUI
import UIKit

struct PhotoPickerView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var pickedImages: [UIImage]
    @State private var selections: [PhotosPickerItem] = []
    @State private var isLoading = false

    var body: some View {
        NavigationStack {
            VStack(spacing: AppTheme.contentSpacing) {
                PhotosPicker(selection: $selections, maxSelectionCount: 10, matching: .images) {
                    Label("Select Photos", systemImage: "photo.on.rectangle")
                        .font(.body.weight(.semibold))
                }
                .buttonStyle(PrimaryButtonStyle())

                if isLoading {
                    ProgressView("Loading photos...")
                        .tint(AppTheme.primary)
                }

                if pickedImages.isEmpty {
                    EmptyStateCardView(
                        title: "No photos selected",
                        systemImage: "photo",
                        message: "Pick one or more photos."
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92))], spacing: 10) {
                            ForEach(Array(pickedImages.enumerated()), id: \.offset) { item in
                                Image(uiImage: item.element)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 92, height: 92)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(AppTheme.accent, lineWidth: 1)
                                    )
                            }
                        }
                    }
                }

                Spacer()
            }
            .padding(.horizontal, AppTheme.contentPadding)
            .padding(.vertical, 14)
            .appScreenBackground()
            .navigationTitle("Photo Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                }
            }
            .onChange(of: selections) { _, newItems in
                Task {
                    await load(items: newItems)
                }
            }
        }
    }

    @MainActor
    private func load(items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isLoading = true

        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                pickedImages.append(image)
            }
        }

        selections.removeAll()
        isLoading = false
    }
}
