import Foundation
import UIKit

enum PDFExportService {
    static func export(entries: [Entry], title: String = "Pen Together Memories") throws -> URL {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PenTogether-Memories-\(UUID().uuidString).pdf")

        try renderer.writePDF(to: fileURL) { context in
            var pageY: CGFloat = 36

            func beginNewPageIfNeeded(requiredHeight: CGFloat = 120) {
                if pageY + requiredHeight > 760 {
                    context.beginPage()
                    pageY = 36
                }
            }

            context.beginPage()

            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .bold),
                .foregroundColor: UIColor.black
            ]
            title.draw(at: CGPoint(x: 36, y: pageY), withAttributes: titleAttributes)
            pageY += 44

            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .medium
            dateFormatter.timeStyle = .short

            for entry in entries.sorted(by: { $0.createdAt < $1.createdAt }) {
                beginNewPageIfNeeded(requiredHeight: 150)

                let heading = "• \(entry.title?.isEmpty == false ? entry.title! : "Untitled")"
                heading.draw(at: CGPoint(x: 36, y: pageY), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 16, weight: .semibold),
                    .foregroundColor: UIColor.black
                ])
                pageY += 24

                let meta = "\(dateFormatter.string(from: entry.createdAt)) • \(entry.visibility.title)"
                meta.draw(at: CGPoint(x: 36, y: pageY), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 12, weight: .regular),
                    .foregroundColor: UIColor.darkGray
                ])
                pageY += 20

                let body = (entry.bodyText ?? "").isEmpty ? "(No body text)" : (entry.bodyText ?? "")
                let bodyRect = CGRect(x: 36, y: pageY, width: 540, height: 200)
                body.draw(in: bodyRect, withAttributes: [
                    .font: UIFont.systemFont(ofSize: 13, weight: .regular),
                    .foregroundColor: UIColor.black
                ])

                pageY += min(140, CGFloat(max(body.count / 4, 70))) + 20
            }
        }

        return fileURL
    }
}
