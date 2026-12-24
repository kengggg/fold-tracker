import Foundation

struct DailyGoals: Codable, Equatable, Sendable {
    var hingeOpen: Int
    var hingeClose: Int
    var deviceUnlock: Int
    var notificationsEnabled: Bool

    static let limitRange = 1...999

    static let `default` = DailyGoals(
        hingeOpen: 40,
        hingeClose: 40,
        deviceUnlock: 80,
        notificationsEnabled: true
    )

    func limit(for type: FoldEventType) -> Int {
        switch type {
        case .hingeOpen: hingeOpen
        case .hingeClose: hingeClose
        case .deviceUnlock: deviceUnlock
        }
    }

    mutating func setLimit(_ value: Int, for type: FoldEventType) {
        let clamped = min(max(value, Self.limitRange.lowerBound), Self.limitRange.upperBound)
        switch type {
        case .hingeOpen: hingeOpen = clamped
        case .hingeClose: hingeClose = clamped
        case .deviceUnlock: deviceUnlock = clamped
        }
    }
}

enum DailyGoalsStore {
    static func load(from defaults: UserDefaults = AppGroup.defaults) -> DailyGoals {
        guard let data = defaults.data(forKey: AppGroup.goalsKey),
              let goals = try? JSONDecoder().decode(DailyGoals.self, from: data) else {
            return .default
        }
        return goals
    }

    static func save(_ goals: DailyGoals, to defaults: UserDefaults = AppGroup.defaults) {
        if let data = try? JSONEncoder().encode(goals) {
            defaults.set(data, forKey: AppGroup.goalsKey)
        }
    }
}

extension AppGroup {
    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }
}
