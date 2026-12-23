import SwiftData
import SwiftUI
import UserNotifications

@main
struct FoldTrackerApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try Persistence.makeContainer()
        } catch {
            fatalError("Failed to open FoldTracker store: \(error)")
        }

        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared

        if ProcessInfo.processInfo.arguments.contains("-resetStore") {
            try? EventStore.deleteAll(container: container)
        }
        if ProcessInfo.processInfo.arguments.contains("-seedSampleData") {
            try? EventStore.seedSampleData(container: container)
        } else if let records = try? EventStore.fetchRecords(from: container) {
            WidgetSnapshotStore.refresh(from: records)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}

final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationPresenter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
