import SwiftUI
import VisionKit
import UIKit

struct DocumentScannerView: UIViewControllerRepresentable {
    var onScannedImages: ([UIImage]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onScannedImages: onScannedImages)
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onScannedImages: ([UIImage]) -> Void

        init(onScannedImages: @escaping ([UIImage]) -> Void) {
            self.onScannedImages = onScannedImages
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            controller.dismiss(animated: true)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let images = (0 ..< scan.pageCount).map { scan.imageOfPage(at: $0) }
            onScannedImages(images)
            controller.dismiss(animated: true)
        }
    }
}
