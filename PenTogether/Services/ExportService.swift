import Foundation
import UIKit

protocol ExportService {
    func exportEntries(entries: [Entry]) -> URL?
}

final class LocalExportService: ExportService {
    func exportEntries(entries: [Entry]) -> URL? {
        let timestamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let pdfURL = FileManager.default.temporaryDirectory.appendingPathComponent("PenTogetherExport-\(timestamp).pdf")

        let pageSize = CGSize(width: 612, height: 792)
        let pageBounds = CGRect(origin: .zero, size: pageSize)
        let renderer = UIGraphicsPDFRenderer(bounds: pageBounds)
        let bodyFont = UIFont.preferredFont(forTextStyle: .body)
        let headingFont = UIFont.preferredFont(forTextStyle: .headline)
        let captionFont = UIFont.preferredFont(forTextStyle: .caption1)
        let margin: CGFloat = 36

        do {
            try renderer.writePDF(to: pdfURL) { context in
                var y: CGFloat = margin
                context.beginPage()

                let titleAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 22)]
                let title = "Pen Together Export"
                title.draw(at: CGPoint(x: margin, y: y), withAttributes: titleAttrs)
                y += 34

                let generated = "Generated \(Date().formatted(date: .abbreviated, time: .shortened))"
                generated.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: captionFont, .foregroundColor: UIColor.secondaryLabel])
                y += 26

                for entry in entries.sorted(by: { $0.createdAt < $1.createdAt }) {
                    if y > pageSize.height - 180 {
                        context.beginPage()
                        y = margin
                    }

                    let heading = entry.title ?? "Entry"
                    heading.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: headingFont, .foregroundColor: UIColor.label])
                    y += 22

                    let meta = "\(entry.createdAt.formatted(date: .abbreviated, time: .shortened)) • \(entry.visibility.displayName)"
                    meta.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: captionFont, .foregroundColor: UIColor.secondaryLabel])
                    y += 18

                    let bodyRect = CGRect(x: margin, y: y, width: pageSize.width - margin * 2, height: 72)
                    entry.body.draw(
                        with: bodyRect,
                        options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                        attributes: [.font: bodyFont, .foregroundColor: UIColor.label],
                        context: nil
                    )
                    y += 80

                    if let image = firstAvailableImage(for: entry) {
                        let imageRect = CGRect(x: margin, y: y, width: min(220, pageSize.width - margin * 2), height: 140)
                        image.draw(in: imageRect)
                        y += imageRect.height + 10
                    }

                    y += 8
                    UIColor.separator.setStroke()
                    let separator = UIBezierPath()
                    separator.move(to: CGPoint(x: margin, y: y))
                    separator.addLine(to: CGPoint(x: pageSize.width - margin, y: y))
                    separator.lineWidth = 1
                    separator.stroke()
                    y += 14
                }
            }

            return pdfURL
        } catch {
            print("Export failed: \(error)")
            return nil
        }
    }

    private func firstAvailableImage(for entry: Entry) -> UIImage? {
        for path in entry.attachments + entry.scannedPages {
            if let image = UIImage(contentsOfFile: path) {
                return image
            }
            if let url = URL(string: path),
               url.scheme?.hasPrefix("http") == true,
               let data = try? Data(contentsOf: url),
               let image = UIImage(data: data) {
                return image
            }
        }
        return nil
    }
}
