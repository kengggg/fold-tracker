import Foundation

struct WidgetSnapshot: Codable, Equatable, Sendable {
    var generatedAt: Date
    var today: DayCount
    var lastHinge: FoldEventType?
    var goals: DailyGoals

    var hingeCaption: String {
        switch lastHinge {
        case .hingeOpen: "Last logged open"
        case .hingeClose: "Last logged closed"
        default: "No hinge log"
        }
    }

    static let empty = WidgetSnapshot(
        generatedAt: .distantPast,
        today: DayCount(day: Calendar.current.startOfDay(for: .now), hingeOpen: 0, hingeClose: 0, deviceUnlock: 0),
        lastHinge: nil,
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

    static func refresh(from records: [FoldEventRecord], now: Date = .now, to defaults: UserDefaults = AppGroup.defaults) {
        let today = EventAnalytics.counts(for: records, on: now)
        // The event store and EventAnalytics.records both return chronological records.
        let lastHinge = records.last { $0.type != .deviceUnlock }
        let snapshot = WidgetSnapshot(
            generatedAt: now,
            today: today,
            lastHinge: lastHinge?.type,
            goals: DailyGoalsStore.load()
        )
        save(snapshot, to: defaults)
    }
}
