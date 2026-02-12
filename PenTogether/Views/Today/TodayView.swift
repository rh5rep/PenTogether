import SwiftUI

struct TodayView: View {
    enum FeedScope: String, CaseIterable, Identifiable {
        case friends = "Friends"
        case global = "Global"
        case privateArchive = "Private"

        var id: String { rawValue }
    }

    @EnvironmentObject private var store: AppStore
    @State private var selectedScope: FeedScope = .friends

    private var currentEntries: [Entry] {
        switch selectedScope {
        case .friends:
            return store.groupFeedEntries
        case .global:
            return store.publicFeedEntries
        case .privateArchive:
            return store.privateEntries
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                    AppHeaderView(subtitle: "Calm journaling and memory sharing")

                    Picker("Feed", selection: $selectedScope) {
                        ForEach(FeedScope.allCases) { scope in
                            Text(scope.rawValue).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)

                    if currentEntries.isEmpty {
                        EmptyStateCardView(
                            title: "No entries yet",
                            systemImage: "tray",
                            message: "Create an entry or invite people into your groups."
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(currentEntries.prefix(15)) { entry in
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
                }
                .padding(.horizontal, AppTheme.contentPadding)
                .padding(.vertical, 14)
            }
            .appScreenBackground()
            .navigationTitle("Home Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        FeedView()
                    } label: {
                        Label("Global", systemImage: "globe")
                            .foregroundStyle(.white)
                    }
                }
            }
        }
    }
}

struct TodayView_Previews: PreviewProvider {
    static var previews: some View {
        SwiftUI.Group {
            TodayView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.light)
                .previewDisplayName("Home Light")

            TodayView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.dark)
                .previewDisplayName("Home Dark")
        }
    }
}
