import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                    AppHeaderView(subtitle: "Global posts from everyone")

                    if store.publicFeedEntries.isEmpty {
                        EmptyStateCardView(
                            title: "Global feed is quiet",
                            systemImage: "globe.americas",
                            message: "Share a public entry to start the conversation."
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(store.publicFeedEntries) { entry in
                                NavigationLink {
                                    EntryDetailView(
                                        entry: entry,
                                        groupName: store.groupName(for: entry.groupId),
                                        postedBy: store.posterLabel(for: entry),
                                        avatarURL: store.profileAvatarURL(for: entry.ownerID)
                                    )
                                } label: {
                                    FeedEntryRow(
                                        entry: entry,
                                        groupName: store.groupName(for: entry.groupId),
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
            .navigationTitle("Global Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
    }
}

struct FeedView_Previews: PreviewProvider {
    static var previews: some View {
        SwiftUI.Group {
            FeedView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.light)
                .previewDisplayName("Global Light")

            FeedView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.dark)
                .previewDisplayName("Global Dark")
        }
    }
}
