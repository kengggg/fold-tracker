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
            RootView().modifier(HingeObservation())
        }
        .modelContainer(container)
    }
}

private struct HingeObservation: ViewModifier {
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content
                .onHingeChange(isEnabled: phase == .active) { _, update in
                    let posture: HingeState.Posture
                    switch phase == .active ? update.hinge?.status : nil {
                    case .closed: posture = .closed
                    case .partiallyOpen, .fullyOpen: posture = .open
                    default: posture = .unknown
                    }
                    HingeState.shared.posture = posture
                }
                .onChange(of: phase) { _, phase in
                    if phase != .active { HingeState.shared.posture = .unknown }
                }
                .onDisappear { HingeState.shared.posture = .unknown }
        } else {
            content
        }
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
