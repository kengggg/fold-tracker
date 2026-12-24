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
            #expect(data.sessions.map(\.isOpen) == (open ? [true] : []))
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
            #expect(data.sessions.count == count + 1)
            #expect(data.completedCount == count)
            #expect(data.average == average)
            #expect(data.longest == longest)
        }
    }
}
