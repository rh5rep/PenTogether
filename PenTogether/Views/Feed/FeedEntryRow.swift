import SwiftUI
import UIKit

struct FeedEntryRow: View {
    let entry: Entry
    let groupName: String
    let postedBy: String
    let avatarURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                FeedAvatarView(avatarURL: avatarURL)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title ?? "Untitled")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)

                    Text(postedBy)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Text(entry.visibility.displayName)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.accent)
                    .foregroundStyle(AppTheme.textPrimary)
                    .clipShape(Capsule())
            }

            if entry.visibility == .group {
                Text(groupName)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if !entry.isRevealed, let revealAt = entry.revealAt {
                SealedEntryView(entryTitle: entry.title ?? "Untitled", revealDate: revealAt)
            } else {
                Text(entry.body)
                    .font(.body)
                    .foregroundStyle(AppTheme.textPrimary)

                if let firstMediaReference = (entry.attachments + entry.scannedPages).first {
                    MediaReferenceImage(reference: firstMediaReference, height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            Text(entry.createdAt, format: .dateTime.month().day().year().hour().minute())
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .brandedCard()
    }
}

struct EntryDetailView: View {
    let entry: Entry
    let groupName: String
    let postedBy: String
    let avatarURL: URL?

    @State private var presentedMediaReference: String?

    private var mediaPaths: [String] {
        entry.attachments + entry.scannedPages
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        FeedAvatarView(avatarURL: avatarURL)
                            .frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title ?? "Entry")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AppTheme.primary)

                            Text("Posted by \(postedBy)")
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    if entry.visibility == .group {
                        Text("Group: \(groupName)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    Text(entry.createdAt, format: .dateTime.month().day().year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .brandedCard()

                if !entry.isRevealed, let revealAt = entry.revealAt {
                    SealedEntryView(entryTitle: entry.title ?? "Entry", revealDate: revealAt)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(entry.body)
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)

                        if mediaPaths.isEmpty {
                            Text("No media attached.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                ForEach(mediaPaths, id: \.self) { path in
                                    Button {
                                        presentedMediaReference = path
                                    } label: {
                                        MediaReferenceImage(reference: path, height: 130)
                                            .frame(maxWidth: .infinity)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .brandedCard()
                }
            }
            .padding(.horizontal, AppTheme.contentPadding)
            .padding(.vertical, 14)
        }
        .appScreenBackground()
        .navigationTitle("Entry")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.primary, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fullScreenCover(isPresented: Binding(
            get: { presentedMediaReference != nil },
            set: { if !$0 { presentedMediaReference = nil } }
        )) {
            if let presentedMediaReference {
                FullscreenImageView(reference: presentedMediaReference) {
                    self.presentedMediaReference = nil
                }
            }
        }
    }
}

private struct FeedAvatarView: View {
    let avatarURL: URL?

    var body: some View {
        ZStack {
            if let avatarURL {
                AsyncImage(url: avatarURL) { phase in
                    switch phase {
                    case let .success(image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(AppTheme.secondary)
                    }
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AppTheme.secondary)
            }
        }
        .frame(width: 30, height: 30)
        .clipShape(Circle())
    }
}

private struct MediaReferenceImage: View {
    let reference: String
    let height: CGFloat

    var body: some View {
        if let remoteURL = URL(string: reference), remoteURL.scheme?.hasPrefix("http") == true {
            AsyncImage(url: remoteURL) { phase in
                switch phase {
                case let .success(image):
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(height: height)
                case .empty:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                default:
                    Image(systemName: "photo")
                        .font(.title3)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background(AppTheme.fieldBackground)
                }
            }
        } else if let localImage = UIImage(contentsOfFile: reference) {
            Image(uiImage: localImage)
                .resizable()
                .scaledToFill()
                .frame(height: height)
        } else {
            Image(systemName: "photo")
                .font(.title3)
                .foregroundStyle(AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(AppTheme.fieldBackground)
        }
    }
}

private struct FullscreenImageView: View {
    let reference: String
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let remoteURL = URL(string: reference), remoteURL.scheme?.hasPrefix("http") == true {
                AsyncImage(url: remoteURL) { phase in
                    switch phase {
                    case let .success(image):
                        image
                            .resizable()
                            .scaledToFit()
                            .ignoresSafeArea()
                    case .empty:
                        ProgressView()
                            .tint(.white)
                    default:
                        Image(systemName: "photo")
                            .font(.largeTitle)
                            .foregroundStyle(.white)
                    }
                }
            } else if let image = UIImage(contentsOfFile: reference) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()
            } else {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.white)
            }

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding()
            }
            .buttonStyle(.plain)
        }
    }
}
