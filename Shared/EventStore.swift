import Foundation
import SwiftData
import WidgetKit

enum EventStore {
    @discardableResult
    static func append(
        _ type: FoldEventType,
        timestamp: Date = .now,
        container: ModelContainer? = nil
    ) throws -> FoldEventRecord {
        let resolved = try container ?? Persistence.makeContainer()
        let context = ModelContext(resolved)
        let event = FoldEvent(type: type, timestamp: timestamp)
        context.insert(event)
        try context.save()

        let records = try fetchRecords(from: resolved)
        WidgetSnapshotStore.refresh(from: records, now: timestamp)
        WidgetCenter.shared.reloadAllTimelines()
        GoalNotifier.evaluate(records: records, now: timestamp)
        return FoldEventRecord(event)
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
