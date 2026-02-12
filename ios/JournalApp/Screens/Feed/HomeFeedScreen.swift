import SwiftUI

struct HomeFeedScreen: View {
    @ObservedObject var viewModel: FeedViewModel
    @State private var selectedEntry: Entry?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                AppHeader(title: "Home Feed", subtitle: "Friends, groups, and your entries")

                if viewModel.homeEntries.isEmpty && !viewModel.isLoadingHome {
                    Text("No entries yet. Create one to get started.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 36)
                }

                ForEach(viewModel.homeEntries) { entry in
                    EntryCard(entry: entry) {
                        selectedEntry = entry
                    }
                    .padding(.horizontal, 16)
                    .onAppear {
                        if entry.id == viewModel.homeEntries.last?.id {
                            Task { await viewModel.loadHomeFeed(reset: false) }
                        }
                    }
                }

                if viewModel.isLoadingHome {
                    ProgressView()
                        .padding()
                }
            }
            .padding(.vertical, 8)
        }
        .appBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await viewModel.loadHomeFeed(reset: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .task {
            if viewModel.homeEntries.isEmpty {
                await viewModel.loadHomeFeed(reset: true)
            }
        }
        .sheet(item: $selectedEntry) { entry in
            NavigationStack {
                EntryDetailScreen(entry: entry, feedViewModel: viewModel)
            }
        }
    }
}
