import Foundation
import Observation
import SwiftData
import WidgetKit

enum HingeLogError: LocalizedError {
    case closed, open, duplicate, clock

    var errorDescription: String? {
        switch self {
        case .closed: "Unfold the phone before logging Open."
        case .open: "Fold the phone before logging Close."
        case .duplicate: "This hinge event was already logged."
        case .clock: "The last hinge event is in the future. Check the device clock."
        }
    }
}

/// A foreground reading can veto a log. Without a reading (including background
/// Shortcuts), the supplied event is the only input. Never persist a posture.
@MainActor @Observable
final class HingeState {
    enum Posture { case unknown, closed, open }

    static let shared = HingeState()
    var posture: Posture = .unknown

    func rejection(for type: FoldEventType, after last: FoldEventType?) -> HingeLogError? {
        guard type != .deviceUnlock else { return nil }
        if type == .hingeOpen && posture == .closed { return .closed }
        if type == .hingeClose && posture == .open { return .open }
        return type == last ? .duplicate : nil
    }
}

enum EventStore {
    /// Serialize the check and save across Today and App Intents. A repeated
    /// hinge event is a no-op, including when an Unlock occurred in between.
    @MainActor
    @discardableResult
    static func append(
        _ type: FoldEventType,
        timestamp: Date = .now,
        container: ModelContainer? = nil,
        hinge: HingeState = .shared
    ) throws -> Bool {
        let resolved = try container ?? Persistence.makeContainer()
        let context = ModelContext(resolved)
        if type != .deviceUnlock {
            let open = FoldEventType.hingeOpen.rawValue
            let close = FoldEventType.hingeClose.rawValue
            var query = FetchDescriptor<FoldEvent>(
                predicate: #Predicate { $0.typeRaw == open || $0.typeRaw == close },
                sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
            )
            query.fetchLimit = 1
            let last = try context.fetch(query).first
            if let reason = hinge.rejection(for: type, after: last?.type) {
                if reason == .duplicate { return false }
                throw reason
            }
            if let last, last.timestamp > timestamp { throw HingeLogError.clock }
        }
        let event = FoldEvent(type: type, timestamp: timestamp)
        context.insert(event)
        try context.save()

        guard !resolved.configurations.contains(where: \.isStoredInMemoryOnly) else { return true }
        let records = try fetchRecords(from: resolved)
        WidgetSnapshotStore.refresh(from: records, now: timestamp)
        WidgetCenter.shared.reloadAllTimelines()
        GoalNotifier.evaluate(records: records, now: timestamp)
        return true
    }

    static func fetchRecords(from container: ModelContainer) throws -> [FoldEventRecord] {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<FoldEvent>(sortBy: [SortDescriptor(\.timestamp, order: .forward)])
        return try context.fetch(descriptor).map(FoldEventRecord.init)
    }

    static func fetchRecords() throws -> [FoldEventRecord] {
        try fetchRecords(from: Persistence.makeContainer())
    }

    static func deleteAll(container: ModelContainer? = nil) throws {
        let resolved = try container ?? Persistence.makeContainer()
        let context = ModelContext(resolved)
        try context.delete(model: FoldEvent.self)
        try context.save()
        WidgetSnapshotStore.refresh(from: [])
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func seedSampleData(container: ModelContainer, now: Date = .now, calendar: Calendar = .current) throws {
        try deleteAll(container: container)
        let context = ModelContext(container)

        for dayOffset in 0..<10 {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: calendar.startOfDay(for: now)) else {
                continue
            }
            let opens = 3 + (dayOffset % 4)
            for index in 0..<opens {
                let opened: Date
                if dayOffset == 0 {
                    opened = now.addingTimeInterval(TimeInterval(-(opens - index) * 45 * 60))
                } else if let scheduled = calendar.date(bySettingHour: 8 + index * 2, minute: 10 + index, second: 0, of: day) {
                    opened = scheduled
                } else {
                    continue
                }
                let closed = opened.addingTimeInterval(TimeInterval((12 + index * 7) * 60))
                let unlocked = opened.addingTimeInterval(60)
                if opened <= now {
                    context.insert(FoldEvent(type: .hingeOpen, timestamp: opened))
                    if unlocked <= now {
                        context.insert(FoldEvent(type: .deviceUnlock, timestamp: unlocked))
                    }
                }
                if closed <= now {
                    context.insert(FoldEvent(type: .hingeClose, timestamp: closed))
                }
            }
            if dayOffset > 0, let extraUnlock = calendar.date(bySettingHour: 21, minute: 15, second: 0, of: day), extraUnlock <= now {
                context.insert(FoldEvent(type: .deviceUnlock, timestamp: extraUnlock))
            }
        }

        try context.save()
        let records = try fetchRecords(from: container)
        WidgetSnapshotStore.refresh(from: records, now: now)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
