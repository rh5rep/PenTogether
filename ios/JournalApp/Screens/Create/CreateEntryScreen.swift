import PhotosUI
import SwiftUI
import UIKit

struct CreateEntryScreen: View {
    @ObservedObject var viewModel: CreateEntryViewModel
    @ObservedObject var groupsViewModel: GroupsViewModel
    @ObservedObject var onboardingViewModel: OnboardingViewModel

    var didCreateEntry: () async -> Void

    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showScanner = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppHeader(title: "Create Entry", subtitle: "Write, scan, and share")

                BrandedTextField(title: "Title (optional)", text: $viewModel.title)

                BrandedTextField(title: "Write your entry...", text: $viewModel.bodyText, axis: .vertical)
                    .lineLimit(6...14)
                    .accessibilityLabel("Entry body")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Visibility")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Visibility.allCases) { visibility in
                                VisibilityChip(visibility: visibility, isSelected: viewModel.visibility == visibility) {
                                    viewModel.visibility = visibility
                                }
                            }
                        }
                    }
                }

                if viewModel.visibility == .group {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Select Groups")
                            .font(.subheadline.weight(.semibold))

                        if groupsViewModel.groups.isEmpty {
                            Text("No groups yet. Create one in Groups tab.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(groupsViewModel.groups) { group in
                                Toggle(isOn: Binding(
                                    get: { viewModel.selectedGroupIDs.contains(group.id) },
                                    set: { isOn in
                                        if isOn {
                                            viewModel.selectedGroupIDs.insert(group.id)
                                        } else {
                                            viewModel.selectedGroupIDs.remove(group.id)
                                        }
                                    }
                                )) {
                                    Text(group.name)
                                }
                                .toggleStyle(.switch)
                            }
                        }
                    }
                    .padding(12)
                    .background(AppTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Toggle("Set reveal time", isOn: $viewModel.revealEnabled)
                    .tint(AppTheme.secondary)

                if viewModel.revealEnabled {
                    DatePicker("Reveal at", selection: $viewModel.revealAt, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                }

                HStack(spacing: 12) {
                    PhotosPicker(selection: $selectedPhotoItems, maxSelectionCount: 6, matching: .images) {
                        Label("Photos", systemImage: "photo.on.rectangle")
                            .font(.subheadline.weight(.semibold))
                    }

                    Button {
                        showScanner = true
                    } label: {
                        Label("Scan Paper", systemImage: "doc.viewfinder")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .foregroundStyle(AppTheme.secondary)

                if !viewModel.selectedPhotos.isEmpty || !viewModel.scannedPages.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(viewModel.selectedPhotos.enumerated()), id: \.offset) { _, image in
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 90, height: 90)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            ForEach(Array(viewModel.scannedPages.enumerated()), id: \.offset) { _, image in
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 90, height: 90)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(alignment: .bottomTrailing) {
                                        Image(systemName: "doc.text.viewfinder")
                                            .font(.caption2)
                                            .padding(4)
                                            .background(.thinMaterial)
                                            .clipShape(Circle())
                                    }
                            }
                        }
                    }
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                PrimaryButton(title: "Save Entry", isLoading: viewModel.isSaving) {
                    Task {
                        let created = await viewModel.submitEntry(confirmPublic: false)
                        if created != nil {
                            await didCreateEntry()
                            onboardingViewModel.next()
                        }
                    }
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("Create")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if groupsViewModel.groups.isEmpty {
                await groupsViewModel.loadGroups()
            }
        }
        .onChange(of: selectedPhotoItems) { _, items in
            Task {
                var loaded: [UIImage] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        loaded.append(image)
                    }
                }
                viewModel.selectedPhotos = loaded
            }
        }
        .sheet(isPresented: $showScanner) {
            DocumentScannerView { images in
                viewModel.scannedPages = images
            }
        }
        .alert("Post publicly?", isPresented: $viewModel.showPublicConfirm) {
            Button("Post Publicly") {
                Task {
                    let created = await viewModel.submitEntry(confirmPublic: true)
                    if created != nil {
                        await didCreateEntry()
                        onboardingViewModel.next()
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                viewModel.showPublicConfirm = false
            }
        } message: {
            Text("Public entries can be seen worldwide once revealed.")
        }
    }
}
