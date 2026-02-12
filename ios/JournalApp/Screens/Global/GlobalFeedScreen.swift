import SwiftUI

struct GlobalFeedScreen: View {
    @ObservedObject var viewModel: FeedViewModel
    @State private var selectedEntry: Entry?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                AppHeader(title: "Global Feed", subtitle: "Public revealed entries only")

                if viewModel.globalEntries.isEmpty && !viewModel.isLoadingGlobal {
                    Text("No public entries yet.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 36)
                }

                ForEach(viewModel.globalEntries) { entry in
                    EntryCard(entry: entry) {
                        selectedEntry = entry
                    }
                    .padding(.horizontal, 16)
                    .onAppear {
                        if entry.id == viewModel.globalEntries.last?.id {
                            Task { await viewModel.loadGlobalFeed(reset: false) }
                        }
                    }
                }

                if viewModel.isLoadingGlobal {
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
                    Task { await viewModel.loadGlobalFeed(reset: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .task {
            if viewModel.globalEntries.isEmpty {
                await viewModel.loadGlobalFeed(reset: true)
            }
        }
        .sheet(item: $selectedEntry) { entry in
            NavigationStack {
                EntryDetailScreen(entry: entry, feedViewModel: viewModel)
            }
        }
    }
}
