import Foundation

struct NotificationSettingsModel: Codable, Hashable {
    var enabled: Bool
    var reminderDays: [Int]
    var reminderTime: Date
    var quietStart: Date?
    var quietEnd: Date?
    var timezone: String

    static let `default` = NotificationSettingsModel(
        enabled: true,
        reminderDays: [1,2,3,4,5,6,7],
        reminderTime: Date(),
        quietStart: nil,
        quietEnd: nil,
        timezone: TimeZone.current.identifier
    )
}
