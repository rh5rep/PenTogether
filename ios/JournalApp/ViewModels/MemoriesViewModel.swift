import Foundation

@MainActor
final class MemoriesViewModel: ObservableObject {
    @Published private(set) var memories: [Entry] = []
    @Published var selectedDate = Date()
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let service: SupabaseService
    private let pageSize = 30
    private var offset = 0

    init(service: SupabaseService) {
        self.service = service
    }

    func loadMemories(reset: Bool) async {
        if reset {
            memories = []
            offset = 0
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let page = try await service.fetchMemories(limit: pageSize, offset: offset)
            memories = reset ? page : memories + page
            offset += page.count
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var entriesForSelectedDate: [Entry] {
        let calendar = Calendar.current
        return memories.filter { calendar.isDate($0.createdAt, inSameDayAs: selectedDate) }
    }

    func exportDateRange(from start: Date, to end: Date) throws -> URL {
        let filtered = memories.filter { $0.createdAt >= start && $0.createdAt <= end }
        return try PDFExportService.export(entries: filtered)
    }
}
