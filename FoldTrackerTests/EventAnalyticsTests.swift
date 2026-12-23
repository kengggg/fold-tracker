import Foundation
import Testing
@testable import FoldTracker

struct EventAnalyticsTests {
    @Test func countsEventsForASingleDay() {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 9))!
        let records = [
            FoldEventRecord(type: .hingeOpen, timestamp: day),
            FoldEventRecord(type: .hingeClose, timestamp: day.addingTimeInterval(600)),
            FoldEventRecord(type: .deviceUnlock, timestamp: day.addingTimeInterval(60)),
            FoldEventRecord(type: .deviceUnlock, timestamp: day.addingTimeInterval(120)),
            FoldEventRecord(type: .hingeOpen, timestamp: day.addingTimeInterval(86_400))
        ]

        let counts = EventAnalytics.counts(for: records, on: day, calendar: calendar)
        #expect(counts.hingeOpen == 1)
        #expect(counts.hingeClose == 1)
        #expect(counts.deviceUnlock == 2)
    }

    @Test func pairsOpenAndCloseIntoDurations() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let records = [
            FoldEventRecord(type: .hingeOpen, timestamp: start),
            FoldEventRecord(type: .deviceUnlock, timestamp: start.addingTimeInterval(5)),
            FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(90)),
            FoldEventRecord(type: .hingeOpen, timestamp: start.addingTimeInterval(200)),
            FoldEventRecord(type: .hingeOpen, timestamp: start.addingTimeInterval(210)),
            FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(260)),
            FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(300)),
            FoldEventRecord(type: .hingeOpen, timestamp: start.addingTimeInterval(400))
        ]

        let sessions = EventAnalytics.openSessions(from: records)
        #expect(sessions.count == 3)
        #expect(sessions[0].duration() == 90)
        #expect(sessions[1].duration() == 60)
        #expect(sessions[2].isOpen)
        #expect(sessions[2].openedAt == start.addingTimeInterval(400))
    }

    @Test func ignoresCloseWithoutOpen() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let records = [
            FoldEventRecord(type: .hingeClose, timestamp: start),
            FoldEventRecord(type: .hingeOpen, timestamp: start.addingTimeInterval(10)),
            FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(40))
        ]
        let sessions = EventAnalytics.openSessions(from: records)
        #expect(sessions.count == 1)
        #expect(sessions[0].duration() == 30)
    }
}
