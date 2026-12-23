import Foundation

struct WidgetSnapshot: Codable, Equatable, Sendable {
    var generatedAt: Date
    var today: DayCount
    var isCurrentlyOpen: Bool
    var currentOpenStartedAt: Date?
    var goals: DailyGoals

    static let empty = WidgetSnapshot(
        generatedAt: .distantPast,
        today: DayCount(day: Calendar.current.startOfDay(for: .now), hingeOpen: 0, hingeClose: 0, deviceUnlock: 0),
        isCurrentlyOpen: false,
        currentOpenStartedAt: nil,
        goals: .default
    )
}

enum WidgetSnapshotStore {
    static func save(_ snapshot: WidgetSnapshot, to defaults: UserDefaults = AppGroup.defaults) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: AppGroup.snapshotKey)
        }
    }

    static func load(from defaults: UserDefaults = AppGroup.defaults) -> WidgetSnapshot {
        guard let data = defaults.data(forKey: AppGroup.snapshotKey),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }

    static func refresh(from records: [FoldEventRecord], now: Date = .now) {
        let today = EventAnalytics.counts(for: records, on: now)
        let sessions = EventAnalytics.openSessions(from: records)
        let current = sessions.last(where: \.isOpen)
        let snapshot = WidgetSnapshot(
            generatedAt: now,
            today: today,
            isCurrentlyOpen: current != nil,
            currentOpenStartedAt: current?.openedAt,
            goals: DailyGoalsStore.load()
        )
        save(snapshot)
    }
}
