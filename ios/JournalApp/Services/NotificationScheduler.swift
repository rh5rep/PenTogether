import Foundation
import UserNotifications

enum NotificationScheduler {
    static func requestAuthorizationIfNeeded() async {
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            // Keep UX non-blocking for MVP.
        }
    }

    static func scheduleReminderNotifications(settings: NotificationSettingsModel) async {
        await requestAuthorizationIfNeeded()
        let center = UNUserNotificationCenter.current()

        let pending = await center.pendingRequestsAsync()
        let reminderIDs = pending.map(\ .identifier).filter { $0.hasPrefix("journal.reminder.") }
        if !reminderIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: reminderIDs)
        }

        guard settings.enabled else { return }

        let calendar = Calendar.current
        let time = calendar.dateComponents([.hour, .minute], from: settings.reminderTime)

        for weekday in settings.reminderDays {
            var components = DateComponents()
            components.weekday = weekday
            components.hour = time.hour
            components.minute = time.minute

            let content = UNMutableNotificationContent()
            content.title = "Pen Together Reminder"
            content.body = "Take a minute to write today’s journal entry."
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(identifier: "journal.reminder.\(weekday)", content: content, trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                // Ignore scheduling failure in MVP.
            }
        }
    }

    static func scheduleRevealNotification(entryID: UUID, revealAt: Date) async {
        await requestAuthorizationIfNeeded()
        guard revealAt > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Your entry just revealed"
        content.body = "A scheduled Pen Together entry is now visible."
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: revealAt)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: "journal.reveal.\(entryID.uuidString)", content: content, trigger: trigger)

        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            // Ignore scheduling failure in MVP.
        }
    }
}

private extension UNUserNotificationCenter {
    func pendingRequestsAsync() async -> [UNNotificationRequest] {
        await withCheckedContinuation { continuation in
            getPendingNotificationRequests { requests in
                continuation.resume(returning: requests)
            }
        }
    }
}
