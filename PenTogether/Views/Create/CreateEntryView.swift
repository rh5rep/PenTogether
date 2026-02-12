import SwiftUI
import UIKit

struct CreateEntryView: View {
    @EnvironmentObject private var store: AppStore

    @State private var title = ""
    @State private var entryBody = ""
    @State private var visibility: Visibility = .private
    @State private var selectedGroupId: UUID?
    @State private var revealEnabled = false
    @State private var revealAt = Date()

    @State private var attachments: [UIImage] = []
    @State private var scannedPages: [UIImage] = []

    @State private var showPhotoPicker = false
    @State private var showScanner = false
    @State private var showSavedAlert = false
    @State private var showPublicConfirmation = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case title
        case body
    }

    private var canSaveEntry: Bool {
        let hasBody = !entryBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasGroupWhenRequired = visibility != .group || selectedGroupId != nil
        return hasBody && hasGroupWhenRequired
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                    AppHeaderView(subtitle: "Write in-app or scan physical pages")

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Entry Details")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        BrandedTextField(placeholder: "Title (optional)", text: $title)
                            .focused($focusedField, equals: .title)

                        TextEditor(text: $entryBody)
                            .frame(minHeight: 130)
                            .scrollContentBackground(.hidden)
                            .foregroundStyle(AppTheme.textPrimary)
                            .tint(AppTheme.primary)
                            .brandedInputContainer()
                            .focused($focusedField, equals: .body)

                        Picker("Visibility", selection: $visibility) {
                            ForEach(Visibility.allCases) { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)

                        if visibility == .group {
                            if store.groups.isEmpty {
                                Text("Create a group first in the Groups tab.")
                                    .font(.footnote)
                                    .foregroundStyle(AppTheme.textSecondary)
                            } else {
                                Picker("Group", selection: $selectedGroupId) {
                                    Text("Select group").tag(Optional<UUID>.none)
                                    ForEach(store.groups) { group in
                                        Text(group.name).tag(Optional(group.id))
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }

                        Toggle("Set reveal date", isOn: $revealEnabled)
                            .tint(AppTheme.primary)

                        if revealEnabled {
                            DatePicker("Reveal At", selection: $revealAt, displayedComponents: [.date, .hourAndMinute])
                        }
                    }
                    .brandedCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Attachments")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        HStack(spacing: 10) {
                            Button("Add Photo") {
                                showPhotoPicker = true
                            }
                            .buttonStyle(PrimaryButtonStyle())

                            Button("Scan Paper") {
                                showScanner = true
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }

                        if !attachments.isEmpty || !scannedPages.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(Array(attachments.enumerated()), id: \.offset) { item in
                                        ThumbnailView(image: item.element)
                                    }
                                    ForEach(Array(scannedPages.enumerated()), id: \.offset) { item in
                                        ThumbnailView(image: item.element)
                                    }
                                }
                            }
                        }
                    }
                    .brandedCard()

                    Button {
                        if visibility == .public {
                            showPublicConfirmation = true
                        } else {
                            saveEntry()
                        }
                    } label: {
                        Text("Save Entry")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canSaveEntry)
                }
                .padding(.horizontal, AppTheme.contentPadding)
                .padding(.vertical, 14)
            }
            .appScreenBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Create Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .onChange(of: visibility) { _, newVisibility in
                if newVisibility != .group {
                    selectedGroupId = nil
                }
            }
            .onChange(of: revealEnabled) { _, isEnabled in
                if isEnabled {
                    revealAt = Date()
                }
            }
            .sheet(isPresented: $showPhotoPicker) {
                PhotoPickerView(pickedImages: $attachments)
            }
            .sheet(isPresented: $showScanner) {
                DocumentScannerView(scannedImages: $scannedPages) {
                    showScanner = false
                }
                    .ignoresSafeArea()
            }
            .alert("Entry saved", isPresented: $showSavedAlert) {
                Button("OK", role: .cancel) {}
            }
            .alert("Share publicly?", isPresented: $showPublicConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Post Publicly", role: .destructive) {
                    saveEntry()
                }
            } message: {
                Text("This entry will be visible in the global feed once revealed.")
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        focusedField = nil
                    }
                }
            }
        }
    }

    private func saveEntry() {
        focusedField = nil
        let revealDate = revealEnabled ? revealAt : nil
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = cleanTitle.isEmpty
            ? "Entry \(Date().formatted(date: .abbreviated, time: .shortened))"
            : cleanTitle

        store.addEntry(
            title: resolvedTitle,
            body: entryBody,
            visibility: visibility,
            groupId: selectedGroupId,
            revealAt: revealDate,
            attachments: attachments,
            scannedPages: scannedPages
        )

        title = ""
        entryBody = ""
        visibility = .private
        selectedGroupId = nil
        revealEnabled = false
        attachments.removeAll()
        scannedPages.removeAll()
        showSavedAlert = true
    }
}

private struct ThumbnailView: View {
    let image: UIImage

    var body: some View {
        Image(uiImage: image)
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

struct CreateEntryView_Previews: PreviewProvider {
    static var previews: some View {
        SwiftUI.Group {
            CreateEntryView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.light)
                .previewDisplayName("Create Light")

            CreateEntryView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.dark)
                .previewDisplayName("Create Dark")
        }
    }
}
