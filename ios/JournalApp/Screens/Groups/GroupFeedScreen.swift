import SwiftUI

struct GroupFeedScreen: View {
    let group: Group
    @ObservedObject var feedViewModel: FeedViewModel

    @State private var selectedEntry: Entry?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                AppHeader(title: group.name, subtitle: "Invite code: \(group.inviteCode)")

                let entries = feedViewModel.groupEntries[group.id, default: []]

                if entries.isEmpty {
                    Text("No group entries yet.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 32)
                }

                ForEach(entries) { entry in
                    EntryCard(entry: entry) {
                        selectedEntry = entry
                    }
                    .padding(.horizontal, 16)
                    .onAppear {
                        if entry.id == entries.last?.id {
                            Task {
                                await feedViewModel.loadGroupFeed(groupID: group.id, reset: false)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .appBackground()
        .navigationTitle(group.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await feedViewModel.loadGroupFeed(groupID: group.id, reset: true)
        }
        .sheet(item: $selectedEntry) { entry in
            NavigationStack {
                EntryDetailScreen(entry: entry, feedViewModel: feedViewModel)
            }
        }
    }
}
