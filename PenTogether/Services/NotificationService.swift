import Foundation
import UserNotifications

final class NotificationService {
    static let shared = NotificationService()

    private let reminderIdentifierPrefix = "pentogether.reminder"

    private init() {}

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            completion(granted)
        }
    }

    func scheduleReminder(reminderSettings: ReminderSettings) {
        removeReminderRequests()

        guard reminderSettings.enabled else { return }

        let content = UNMutableNotificationContent()
        content.title = "Write something"
        content.body = "It's time to journal in Pen Together."
        content.sound = .default

        let calendar = Calendar.current
        let time = calendar.dateComponents([.hour, .minute], from: reminderSettings.timeOfDay)

        var dateComponents = DateComponents()
        dateComponents.hour = time.hour
        dateComponents.minute = time.minute

        switch reminderSettings.cadence {
        case .daily:
            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: "\(reminderIdentifierPrefix).daily",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request)
        case .selectedDays:
            let days = reminderSettings.selectedWeekdays.isEmpty ? [2] : reminderSettings.selectedWeekdays
            for day in days.sorted() {
                var weekdayComponents = dateComponents
                weekdayComponents.weekday = day
                let trigger = UNCalendarNotificationTrigger(dateMatching: weekdayComponents, repeats: true)
                let request = UNNotificationRequest(
                    identifier: "\(reminderIdentifierPrefix).weekday.\(day)",
                    content: content,
                    trigger: trigger
                )
                UNUserNotificationCenter.current().add(request)
            }
        }
    }

    func cancelReminder() {
        removeReminderRequests()
    }

    func scheduleRevealNotification(for entry: Entry) {
        guard let revealAt = entry.revealAt, revealAt > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "An entry was unsealed"
        content.body = "Your entry titled '\(entry.title ?? "Untitled")' is now available to view."
        content.sound = .default

        let interval = revealAt.timeIntervalSinceNow
        guard interval > 1 else { return }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: "pentogether.reveal.\(entry.id.uuidString)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func removeReminderRequests() {
        var ids = ["\(reminderIdentifierPrefix).daily"]
        ids.append(contentsOf: (1...7).map { "\(reminderIdentifierPrefix).weekday.\($0)" })
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
