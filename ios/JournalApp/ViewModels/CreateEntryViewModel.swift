import Foundation
import UIKit

@MainActor
final class CreateEntryViewModel: ObservableObject {
    @Published var title = ""
    @Published var bodyText = ""
    @Published var visibility: Visibility = .private
    @Published var revealEnabled = false
    @Published var revealAt = Date().addingTimeInterval(3600)
    @Published var selectedGroupIDs: Set<UUID> = []
    @Published var selectedPhotos: [UIImage] = []
    @Published var scannedPages: [UIImage] = []
    @Published var isSaving = false
    @Published var errorMessage: String?
    @Published var showPublicConfirm = false

    private let service: SupabaseService

    init(service: SupabaseService) {
        self.service = service
    }

    func submitEntry(confirmPublic: Bool = false) async -> Entry? {
        if visibility == .group && selectedGroupIDs.isEmpty {
            errorMessage = "Pick at least one group for group visibility."
            return nil
        }

        if visibility == .public && !confirmPublic {
            showPublicConfirm = true
            return nil
        }

        isSaving = true
        defer { isSaving = false }

        let draft = EntryDraft(
            title: title,
            bodyText: bodyText,
            visibility: visibility,
            revealAt: revealEnabled ? revealAt : nil,
            groupIDs: Array(selectedGroupIDs)
        )

        do {
            let created = try await service.createEntry(draft)

            for image in selectedPhotos {
                guard let data = image.jpegData(compressionQuality: 0.82) else { continue }
                _ = try await service.uploadAttachment(entryID: created.id, imageData: data, type: .photo, extractedText: nil)
            }

            for image in scannedPages {
                guard let data = image.jpegData(compressionQuality: 0.8) else { continue }
                let text = await OCRService.recognizeText(from: image)
                _ = try await service.uploadAttachment(entryID: created.id, imageData: data, type: .scan, extractedText: text)
            }

            if let revealAt = draft.revealAt {
                await NotificationScheduler.scheduleRevealNotification(entryID: created.id, revealAt: revealAt)
            }

            clearDraft()
            errorMessage = nil
            return created
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func clearDraft() {
        title = ""
        bodyText = ""
        visibility = .private
        revealEnabled = false
        revealAt = Date().addingTimeInterval(3600)
        selectedGroupIDs = []
        selectedPhotos = []
        scannedPages = []
        showPublicConfirm = false
    }
}
