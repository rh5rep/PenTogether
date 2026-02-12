import SwiftUI
import UIKit

struct CachedAsyncImageView: View {
    let url: URL

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(AppTheme.accent.opacity(0.35))

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
            }
        }
        .task {
            if image == nil {
                await load()
            }
        }
    }

    private func load() async {
        if let cached = ImageCache.shared.image(for: url) {
            image = cached
            return
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let uiImage = UIImage(data: data) else { return }
            ImageCache.shared.setImage(uiImage, for: url)
            image = uiImage
        } catch {
            image = nil
        }
    }
}
