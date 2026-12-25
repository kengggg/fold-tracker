import Foundation

struct DayCount: Identifiable, Hashable, Codable, Sendable {
    var id: Date { day }
    var day: Date
    var hingeOpen: Int
    var hingeClose: Int
    var deviceUnlock: Int

    var total: Int { hingeOpen + hingeClose + deviceUnlock }

    func count(for type: FoldEventType) -> Int {
        switch type {
        case .hingeOpen: hingeOpen
        case .hingeClose: hingeClose
        case .deviceUnlock: deviceUnlock
        }
    }
}

struct OpenSession: Identifiable, Hashable, Sendable {
    let id: UUID
    let openedAt: Date
    let closedAt: Date

    var duration: TimeInterval { closedAt.timeIntervalSince(openedAt) }
}

enum EventAnalytics {
    static func records(from events: [FoldEvent]) -> [FoldEventRecord] {
        events.map(FoldEventRecord.init).sorted { $0.timestamp < $1.timestamp }
    }

    static func counts(
        for records: [FoldEventRecord],
        on day: Date,
        calendar: Calendar = .current
    ) -> DayCount {
        let start = calendar.startOfDay(for: day)
        let matching = records.filter { calendar.isDate($0.timestamp, inSameDayAs: start) }
        return DayCount(
            day: start,
            hingeOpen: matching.filter { $0.type == .hingeOpen }.count,
            hingeClose: matching.filter { $0.type == .hingeClose }.count,
            deviceUnlock: matching.filter { $0.type == .deviceUnlock }.count
        )
    }

    static func dailyTotals(
        for records: [FoldEventRecord],
        days: Int,
        endingOn end: Date = .now,
        calendar: Calendar = .current
    ) -> [DayCount] {
        let endDay = calendar.startOfDay(for: end)
        return (0..<days).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: endDay) else { return nil }
            return counts(for: records, on: day, calendar: calendar)
        }
    }

    /// Pair the first Open with the next Close, ignoring legacy repeats and
    /// Unlock events. Unpaired records only contribute to event counts.
    static func openSessions(from records: [FoldEventRecord]) -> [OpenSession] {
        let hinges = records
            .filter { $0.type == .hingeOpen || $0.type == .hingeClose }
            .sorted { $0.timestamp < $1.timestamp }

        var sessions: [OpenSession] = []
        var pendingOpen: FoldEventRecord?

        for event in hinges {
            switch event.type {
            case .hingeOpen:
                if pendingOpen == nil {
                    pendingOpen = event
                }
            case .hingeClose:
                if let open = pendingOpen {
                    sessions.append(
                        OpenSession(id: open.id, openedAt: open.timestamp, closedAt: event.timestamp)
                    )
                    pendingOpen = nil
                }
            case .deviceUnlock:
                break
            }
        }

        return sessions
    }

    static func sessions(
        from records: [FoldEventRecord],
        on day: Date,
        calendar: Calendar = .current
    ) -> [OpenSession] {
        openSessions(from: records).filter { calendar.isDate($0.openedAt, inSameDayAs: day) }
    }
}
