import SwiftUI

struct MemoriesView: View {
    @EnvironmentObject private var store: AppStore

    @State private var selectedDate = Date()
    @State private var exportURL: URL?
    @State private var showShareSheet = false

    private let exportService: ExportService = LocalExportService()

    private var entriesForDay: [Entry] {
        store.entries(on: selectedDate)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                    AppHeaderView(subtitle: "Private archive inspired by BeReal Memories")

                    CalendarGridView(selectedDate: $selectedDate, entries: store.entries)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Entries")
                                .font(.headline)
                                .foregroundStyle(AppTheme.primary)
                            Spacer()
                            Button("Export") {
                                exportMemories()
                            }
                            .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                            .disabled(store.entries.isEmpty)
                        }

                        if entriesForDay.isEmpty {
                            Text("No memories for this date.")
                                .foregroundStyle(AppTheme.textSecondary)
                        } else {
                            ForEach(entriesForDay) { entry in
                                NavigationLink {
                                    EntryDetailView(
                                        entry: entry,
                                        groupName: store.groupName(for: entry.groupId),
                                        postedBy: store.posterLabel(for: entry),
                                        avatarURL: store.profileAvatarURL(for: entry.ownerID)
                                    )
                                } label: {
                                    EntryCardView(
                                        entry: entry,
                                        postedBy: store.posterLabel(for: entry),
                                        avatarURL: store.profileAvatarURL(for: entry.ownerID)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .brandedCard()
                }
                .padding(.horizontal, AppTheme.contentPadding)
                .padding(.vertical, 14)
            }
            .appScreenBackground()
            .navigationTitle("Memories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .sheet(isPresented: $showShareSheet) {
                if let exportURL {
                    ShareSheetView(activityItems: [exportURL])
                }
            }
        }
    }

    private func exportMemories() {
        exportURL = exportService.exportEntries(entries: store.entries)
        showShareSheet = exportURL != nil
    }
}

struct MemoriesView_Previews: PreviewProvider {
    static var previews: some View {
        SwiftUI.Group {
            MemoriesView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.light)
                .previewDisplayName("Memories Light")

            MemoriesView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.dark)
                .previewDisplayName("Memories Dark")
        }
    }
}
