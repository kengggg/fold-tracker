import Foundation
import UserNotifications

enum GoalNotifier {
    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func authorizationLabel() async -> String {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral:
            return "Notifications allowed"
        case .denied:
            return "Notifications not allowed"
        case .notDetermined:
            return "Not requested"
        @unknown default:
            return "Notification status unknown"
        }
    }

    static func evaluate(records: [FoldEventRecord], now: Date = .now, calendar: Calendar = .current) {
        let goals = DailyGoalsStore.load()
        guard goals.notificationsEnabled else { return }

        let today = EventAnalytics.counts(for: records, on: now, calendar: calendar)
        let dayStamp = dayKey(for: now, calendar: calendar)
        var notified = notifiedMap()

        for type in FoldEventType.allCases {
            let count = today.count(for: type)
            let limit = goals.limit(for: type)
            guard count >= limit else { continue }

            let key = "\(dayStamp).\(type.rawValue)"
            guard notified[key] != true else { continue }

            notified[key] = true
            scheduleNotification(for: type, count: count, limit: limit)
        }

        saveNotifiedMap(notified)
    }

    private static func scheduleNotification(for type: FoldEventType, count: Int, limit: Int) {
        let content = UNMutableNotificationContent()
        content.title = "\(type.title) goal reached"
        content.body = "Today’s \(type.title.lowercased()) count is \(count), which meets your daily goal of \(limit)."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "foldtracker.goal.\(type.rawValue).\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    private static func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }

    private static func notifiedMap() -> [String: Bool] {
        AppGroup.defaults.dictionary(forKey: AppGroup.notifiedGoalsKey) as? [String: Bool] ?? [:]
    }

    private static func saveNotifiedMap(_ map: [String: Bool]) {
        AppGroup.defaults.set(map, forKey: AppGroup.notifiedGoalsKey)
    }
}
