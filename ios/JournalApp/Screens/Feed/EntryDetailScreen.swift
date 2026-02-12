import SwiftUI

struct EntryDetailScreen: View {
    let entry: Entry
    @ObservedObject var feedViewModel: FeedViewModel

    @State private var attachments: [EntryAttachment] = []
    @State private var reportReason = "Spam or abuse"
    @State private var showingReport = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppHeader(title: entry.title?.isEmpty == false ? entry.title! : "Entry Detail", subtitle: entry.createdAt.formatted(date: .abbreviated, time: .shortened))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Visibility: \(entry.visibility.title)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.secondary)

                    if entry.canViewContent {
                        Text(entry.bodyText ?? "No content")
                            .font(.body)
                    } else {
                        Text(entry.revealLabel)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(AppTheme.secondary)
                    }
                }
                .padding(16)
                .background(AppTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 16)

                if !attachments.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Attachments")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        ForEach(attachments) { attachment in
                            if let url = attachment.signedURL {
                                CachedAsyncImageView(url: url)
                                    .frame(height: 180)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))

                                if let extracted = attachment.extractedText, !extracted.isEmpty {
                                    Text(extracted)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                HStack(spacing: 12) {
                    Button("Report") {
                        showingReport = true
                    }
                    .buttonStyle(.bordered)

                    Button("Block User") {
                        Task { await feedViewModel.block(userID: entry.ownerID) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .padding(.top, 8)
        }
        .appBackground()
        .navigationTitle("Entry")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            attachments = await feedViewModel.preloadAttachments(for: entry)
        }
        .alert("Report Entry", isPresented: $showingReport) {
            TextField("Reason", text: $reportReason)
            Button("Submit") {
                Task { await feedViewModel.report(entryID: entry.id, reason: reportReason) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Reports are sent to moderation for review.")
        }
    }
}
