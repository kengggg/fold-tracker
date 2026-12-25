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
        #expect(sessions.map(\.duration) == [90, 60])
        #expect(sessions.map(\.id) == [records[0].id, records[3].id])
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
        #expect(sessions.first?.duration == 30)
    }
}

struct ChartPageTests {
    @Test(arguments: [7, 14, 30, 43, 137])
    func pagesCoverEveryBarOnce(count: Int) {
        for width: CGFloat in [250, 294, 800] {
            for spacing: CGFloat in [16, 20] {
                var remaining = count
                for offset in 0..<count {
                    let page = ChartPage(count: count, plotWidth: width, minimumSpacing: spacing, labelWidth: 68, offset: offset)
                    #expect(page.indices.upperBound == remaining)
                    let pitch = width / CGFloat(page.indices.count)
                    #expect(pitch >= spacing)
                    #expect(pitch - page.barWidth >= 5)
                    #expect(page.ticks.first == page.indices.first)
                    #expect(page.ticks.last == page.indices.last)
                    #expect(page.ticks == Set(page.ticks).sorted())
                    remaining = page.indices.lowerBound
                    if remaining == 0 { break }
                }
                #expect(remaining == 0)
            }
        }
    }

    @Test func largerLabelsReduceTicksWithoutHidingBars() {
        let regular = ChartPage(count: 14, plotWidth: 296, minimumSpacing: 20, labelWidth: 68, offset: 0)
        let large = ChartPage(count: 14, plotWidth: 296, minimumSpacing: 20, labelWidth: 200, offset: 0)
        #expect(regular.indices == 0..<14)
        #expect(large.indices == regular.indices)
        #expect(regular.ticks.count > large.ticks.count)
        #expect(large.ticks == [0, 13])
    }

    @Test func nearbySessionsOccupySeparateSlots() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let sessions = EventAnalytics.openSessions(from: [
            FoldEventRecord(type: .hingeOpen, timestamp: start),
            FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(15)),
            FoldEventRecord(type: .hingeOpen, timestamp: start.addingTimeInterval(16)),
            FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(31))
        ])
        let page = ChartPage(count: sessions.count, plotWidth: 250, minimumSpacing: 16, labelWidth: 68, offset: 0)
        #expect(page.indices == 0..<2)
        #expect(page.ticks == [0, 1])
    }
}

struct ChartDataTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: [7, 14, 30])
    func emptyRangeHasNoPlotOrMeasurements(days: Int) {
        let old = now.addingTimeInterval(-40 * 86_400)
        let olderSession = [
            FoldEventRecord(type: .hingeOpen, timestamp: old),
            FoldEventRecord(type: .hingeClose, timestamp: old.addingTimeInterval(60))
        ]
        for records in [[], olderSession] {
            let data = ChartData(records: records, days: days, now: now)
            #expect(data.dailyTotals.isEmpty)
            #expect(data.sessions.isEmpty)
            #expect(data.completedCount == 0)
            #expect(data.average == nil)
            #expect(data.longest == nil)
        }
    }

    @Test(arguments: [7, 14, 30])
    func countsEventsWithoutACompletedSession(days: Int) {
        var records = [
            FoldEventRecord(type: .deviceUnlock, timestamp: now.addingTimeInterval(-300)),
            FoldEventRecord(type: .hingeClose, timestamp: now.addingTimeInterval(-200))
        ]
        for open in [false, true] {
            if open {
                records.append(FoldEventRecord(type: .hingeOpen, timestamp: now.addingTimeInterval(-100)))
            }
            let data = ChartData(records: records, days: days, now: now)
            #expect(data.dailyTotals.count == days)
            #expect(data.dailyTotals.map(\.total).reduce(0, +) == records.count)
            #expect(data.sessions.isEmpty)
            #expect(data.completedCount == 0)
            #expect(data.average == nil)
            #expect(data.longest == nil)
        }
    }

    @Test(arguments: [7, 14, 30])
    func zeroSecondsIsAMeasurement(days: Int) {
        let records = [
            FoldEventRecord(type: .hingeOpen, timestamp: now),
            FoldEventRecord(type: .hingeClose, timestamp: now)
        ]
        let data = ChartData(records: records, days: days, now: now)
        #expect(data.completedCount == 1)
        #expect(data.average == 0)
        #expect(data.longest == 0)
        #expect(data.average.map(Formatters.duration) == "0s")
    }

    @Test func summaryUsesOpeningDayAndOnlyCompletedSessions() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: now)
        var records: [FoldEventRecord] = []
        for (offset, seconds) in [(29, 360), (13, 180), (6, 60), (2, 0)] {
            let start = calendar.date(byAdding: .day, value: -offset, to: today)!
            records.append(FoldEventRecord(type: .hingeOpen, timestamp: start))
            records.append(FoldEventRecord(type: .hingeClose, timestamp: start.addingTimeInterval(Double(seconds))))
        }
        records.append(FoldEventRecord(type: .hingeOpen, timestamp: now))
        for (days, count, average, longest) in [(7, 2, 30.0, 60.0), (14, 3, 80.0, 180.0), (30, 4, 150.0, 360.0)] {
            let data = ChartData(records: records, days: days, now: now, calendar: calendar)
            #expect(data.sessions.count == count)
            #expect(data.completedCount == count)
            #expect(data.average == average)
            #expect(data.longest == longest)
        }
    }

    @Test func durationNeedsBothEventsAndBelongsToOpeningDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: now)
        let open = FoldEventRecord(type: .hingeOpen, timestamp: midnight.addingTimeInterval(-30))
        let unlock = FoldEventRecord(type: .deviceUnlock, timestamp: midnight)
        let close = FoldEventRecord(type: .hingeClose, timestamp: midnight.addingTimeInterval(60))
        let incomplete = ChartData(records: [open, unlock], days: 7, now: now, calendar: calendar)
        #expect(incomplete.sessions.isEmpty)
        #expect(incomplete.average == nil)
        let records = [close, unlock, open]
        let completed = ChartData(records: records, days: 7, now: now, calendar: calendar)
        #expect(completed.sessions.map(\.duration) == [90])
        #expect(completed.average == 90)
        #expect(completed.longest == 90)
        #expect(completed.dailyTotals.suffix(2).map(\.total) == [1, 2])
        #expect(ChartData(records: records, days: 1, now: now, calendar: calendar).sessions.isEmpty)
    }
}

@MainActor
struct HingeLoggingTests {
    @Test func knownPostureBlocksMismatchesWithoutSynthesizingEvents() throws {
        let store = try Persistence.makeContainer(inMemory: true)
        let hinge = HingeState()
        hinge.posture = .closed
        #expect(throws: HingeLogError.closed) {
            try EventStore.append(.hingeOpen, container: store, hinge: hinge)
        }
        hinge.posture = .open
        #expect(throws: HingeLogError.open) {
            try EventStore.append(.hingeClose, container: store, hinge: hinge)
        }
        #expect(try EventStore.fetchRecords(from: store).isEmpty)
        try EventStore.append(.hingeOpen, container: store, hinge: hinge)
        hinge.posture = .closed
        let records = try EventStore.fetchRecords(from: store)
        #expect(records.map(\.type) == [.hingeOpen])
        #expect(EventAnalytics.openSessions(from: records).isEmpty)
        try EventStore.append(.hingeClose, container: store, hinge: hinge)
        #expect(try EventStore.fetchRecords(from: store).map(\.type) == [.hingeOpen, .hingeClose])
    }

    @Test func backgroundLogsPairAcrossRelaunchAndDeduplicateAcrossUnlocks() throws {
        let store = try Persistence.makeContainer(inMemory: true)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let hinge = HingeState()
        hinge.posture = .open
        try EventStore.append(.hingeOpen, timestamp: start, container: store, hinge: hinge)
        let relaunched = HingeState()
        func log(_ type: FoldEventType, _ seconds: TimeInterval) throws -> Bool {
            try EventStore.append(type, timestamp: start.addingTimeInterval(seconds), container: store, hinge: relaunched)
        }
        #expect(try log(.deviceUnlock, 3))
        #expect(try log(.deviceUnlock, 6))
        #expect(try !log(.hingeOpen, 10))
        #expect(try log(.hingeClose, 90))
        #expect(try !log(.hingeClose, 95))
        #expect(try log(.hingeOpen, 100))
        let records = try EventStore.fetchRecords(from: store)
        #expect(records.map(\.type) == [.hingeOpen, .deviceUnlock, .deviceUnlock, .hingeClose, .hingeOpen])
        #expect(EventAnalytics.openSessions(from: records).map(\.duration) == [90])
    }

    @Test func initialCloseIsCountedAndClockRollbackCannotReorderHingeEvents() throws {
        let store = try Persistence.makeContainer(inMemory: true)
        let hinge = HingeState()
        let start = Date.now
        try EventStore.append(.hingeClose, timestamp: start, container: store, hinge: hinge)
        #expect(throws: HingeLogError.clock) {
            try EventStore.append(.hingeOpen, timestamp: start.addingTimeInterval(-1), container: store, hinge: hinge)
        }
        let records = try EventStore.fetchRecords(from: store)
        #expect(records.map(\.type) == [.hingeClose])
        #expect(EventAnalytics.openSessions(from: records).isEmpty)
    }

    @Test func widgetLabelsOnlyDescribeRecordedEvents() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var records: [FoldEventRecord] = []
        func caption(after type: FoldEventType) -> String {
            records.append(FoldEventRecord(type: type, timestamp: .now))
            WidgetSnapshotStore.refresh(from: records, to: defaults)
            return WidgetSnapshotStore.load(from: defaults).hingeCaption
        }
        #expect(caption(after: .deviceUnlock) == "No hinge log")
        #expect(caption(after: .hingeOpen) == "Last logged open")
        #expect(caption(after: .deviceUnlock) == "Last logged open")
        #expect(caption(after: .hingeClose) == "Last logged closed")
    }
}
