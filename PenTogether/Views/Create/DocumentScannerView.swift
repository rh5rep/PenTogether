import SwiftUI
import VisionKit

struct DocumentScannerView: UIViewControllerRepresentable {
    @Binding var scannedImages: [UIImage]
    var onComplete: (() -> Void)? = nil

    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        var parent: DocumentScannerView

        init(parent: DocumentScannerView) {
            self.parent = parent
        }

        func documentCamera(_ controller: VNDocumentCameraViewController, didScanDocuments scan: VNDocumentCameraScan) {
            var captured: [UIImage] = []
            for index in 0..<scan.pageCount {
                captured.append(scan.imageOfPage(at: index))
            }
            DispatchQueue.main.async { [self] in
                self.parent.scannedImages.append(contentsOf: captured)
                self.parent.onComplete?()
                controller.dismiss(animated: true)
            }
        }

        func documentCameraDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.onComplete?()
            controller.dismiss(animated: true)
        }

        func documentCamera(_ controller: VNDocumentCameraViewController, didFailToScanDocumentsWithError error: Error) {
            parent.onComplete?()
            controller.dismiss(animated: true)
            print("Scanner failed: \(error.localizedDescription)")
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scannerViewController = VNDocumentCameraViewController()
        scannerViewController.delegate = context.coordinator
        return scannerViewController
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}
}
