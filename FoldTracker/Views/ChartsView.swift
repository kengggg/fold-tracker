import Charts
import SwiftData
import SwiftUI

struct ChartsView: View {
    @Query(sort: \FoldEvent.timestamp, order: .forward) private var events: [FoldEvent]
    @State private var rangeDays = 14

    private var records: [FoldEventRecord] {
        EventAnalytics.records(from: events)
    }

    private var dailyTotals: [DayCount] {
        EventAnalytics.dailyTotals(for: records, days: rangeDays)
    }

    private var durationPoints: [DurationPoint] {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -(rangeDays - 1), to: calendar.startOfDay(for: .now)) ?? .now
        return EventAnalytics.openSessions(from: records)
            .filter { $0.openedAt >= start }
            .map { session in
                DurationPoint(
                    id: session.id,
                    openedAt: session.openedAt,
                    minutes: session.duration() / 60,
                    isOpen: session.isOpen
                )
            }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Picker("Range", selection: $rangeDays) {
                        Text("7 days").tag(7)
                        Text("14 days").tag(14)
                        Text("30 days").tag(30)
                    }
                    .pickerStyle(.segmented)

                    dailyChart
                    durationChart
                    durationSummary
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Charts")
        }
    }

    private var dailyChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Daily totals")
                .font(.headline)
            Chart {
                ForEach(dailyTotals) { day in
                    ForEach(FoldEventType.allCases) { type in
                        BarMark(
                            x: .value("Day", day.day, unit: .day),
                            y: .value("Count", day.count(for: type))
                        )
                        .foregroundStyle(by: .value("Type", type.title))
                    }
                }
            }
            .chartForegroundStyleScale([
                FoldEventType.hingeOpen.title: FoldEventType.hingeOpen.tint,
                FoldEventType.hingeClose.title: FoldEventType.hingeClose.tint,
                FoldEventType.deviceUnlock.title: FoldEventType.deviceUnlock.tint
            ])
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: rangeDays > 14 ? 5 : 2)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 240)
            .accessibilityIdentifier("chart-daily-totals")
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var durationChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Open durations")
                .font(.headline)
            Text("Each bar is a paired hinge open and the next hinge close.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            if durationPoints.isEmpty {
                ContentUnavailableView(
                    "No open sessions",
                    systemImage: "chart.bar",
                    description: Text("Log a hinge open and a later hinge close to measure duration.")
                )
                .frame(height: 180)
            } else {
                Chart(durationPoints) { point in
                    BarMark(
                        x: .value("Opened", point.openedAt),
                        y: .value("Minutes", point.minutes)
                    )
                    .foregroundStyle(point.isOpen ? Color.orange : FoldEventType.hingeOpen.tint)
                }
                .chartYAxisLabel("Minutes")
                .frame(height: 240)
                .accessibilityIdentifier("chart-open-durations")
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var durationSummary: some View {
        let completed = durationPoints.filter { !$0.isOpen }
        let average = completed.isEmpty ? 0 : completed.map(\.minutes).reduce(0, +) / Double(completed.count)
        let longest = completed.map(\.minutes).max() ?? 0

        return VStack(alignment: .leading, spacing: 8) {
            Text("Duration summary")
                .font(.headline)
            LabeledContent("Completed sessions", value: "\(completed.count)")
            LabeledContent("Average open", value: Formatters.duration(average * 60))
            LabeledContent("Longest open", value: Formatters.duration(longest * 60))
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct DurationPoint: Identifiable {
    var id: UUID
    var openedAt: Date
    var minutes: Double
    var isOpen: Bool
}
