import Foundation

struct ReminderSettings: Identifiable, Codable {
    var id: UUID = UUID()
    var cadence: Cadence = .daily
    var timeOfDay: Date = Date()
    var enabled: Bool = false
    var selectedWeekdays: [Int] = [2]

    enum Cadence: String, CaseIterable, Codable, Identifiable {
        case daily
        case selectedDays

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .daily:
                return "Daily"
            case .selectedDays:
                return "Selected Days"
            }
        }
    }
}
