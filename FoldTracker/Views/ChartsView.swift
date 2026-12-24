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

    private var legendItems: some View {
        ForEach(FoldEventType.allCases) { type in
            HStack(spacing: 5) {
                Image(systemName: "circle.fill")
                    .foregroundStyle(type.tint)
                    .imageScale(.small)
                Text(type.title)
            }
        }
    }

    private var dailyChart: some View {
        let days = dailyTotals
        return VStack(alignment: .leading, spacing: 12) {
            Text("Daily totals")
                .font(.headline)
            PagedBarChart(
                dates: days.map(\.day),
                kind: .days,
                maximum: Double(days.map(\.total).max() ?? 0)
            ) { index, width in
                let day = days[index]
                ForEach(FoldEventType.allCases) { type in
                    BarMark(
                        x: .value("Day", index),
                        y: .value("Count", Double(day.count(for: type))),
                        width: width
                    )
                    .foregroundStyle(type.tint)
                    .accessibilityLabel("\(day.day.formatted(date: .abbreviated, time: .omitted)), \(type.title)")
                    .accessibilityValue("\(day.count(for: type))")
                }
            }
            .id(rangeDays)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { legendItems }
                VStack(alignment: .leading, spacing: 8) { legendItems }
            }
            .font(.subheadline)
            .foregroundStyle(Color.supportingText)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var durationChart: some View {
        let points = durationPoints
        return VStack(alignment: .leading, spacing: 12) {
            Text("Open durations")
                .font(.headline)
            Text("One bar per session in opening order. Time gaps are omitted.")
                .font(.subheadline)
                .foregroundStyle(Color.supportingText)
            if points.isEmpty {
                ContentUnavailableView(
                    "No open sessions",
                    systemImage: "chart.bar",
                    description: Text("Log a hinge open and a later hinge close to measure duration.")
                )
                .frame(height: 180)
            } else {
                PagedBarChart(
                    dates: points.map(\.openedAt),
                    kind: .sessions,
                    maximum: points.map(\.minutes).max() ?? 0
                ) { index, width in
                    let point = points[index]
                    BarMark(
                        x: .value("Session", index),
                        y: .value("Minutes", point.minutes),
                        width: width
                    )
                    .foregroundStyle(point.isOpen ? Color.orange : FoldEventType.hingeOpen.tint)
                    .accessibilityLabel("Opened \(point.openedAt.formatted(date: .abbreviated, time: .standard))")
                    .accessibilityValue(Formatters.duration(point.minutes * 60))
                }
                .id(rangeDays)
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

/// Pages count back from the newest records. Spread bars evenly so the oldest
/// page doesn't end up with a single oversized bar when the width changes.
struct ChartPage {
    let indices: Range<Int>
    let ticks: [Int]
    let barWidth: CGFloat

    init(count: Int, plotWidth: CGFloat, minimumSpacing: CGFloat, labelWidth: CGFloat, offset: Int) {
        let capacity = max(1, Int(plotWidth / minimumSpacing))
        let pages = max(1, (count + capacity - 1) / capacity)
        let page = min(max(0, offset), pages - 1)
        let lower = count * (pages - page - 1) / pages
        let upper = count * (pages - page) / pages
        indices = lower..<upper
        let slots = upper - lower
        barWidth = min(40, 0.65 * plotWidth / CGFloat(max(1, slots)))

        let labels = min(slots, max(2, Int(plotWidth / labelWidth)))
        let intervals = max(1, labels - 1)
        ticks = (0..<labels).map { lower + ($0 * (slots - 1) + intervals / 2) / intervals }
    }
}

private struct PagedBarChart<Marks: ChartContent>: View {
    enum Kind { case days, sessions }

    let dates: [Date]
    let kind: Kind
    let maximum: Double
    @ChartContentBuilder let marks: (Int, MarkDimension) -> Marks

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .footnote) private var labelWidth: CGFloat = 68
    @State private var plotWidth: CGFloat = 300
    @State private var offset = 0

    private var gridLine: some AxisMark {
        AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
            .foregroundStyle(Color.primary.opacity(contrast == .increased ? 0.45 : 0.25))
    }

    var body: some View {
        let page = ChartPage(
            count: dates.count, plotWidth: plotWidth,
            minimumSpacing: kind == .days ? 20 : 16,
            labelWidth: labelWidth, offset: offset
        )
        let first = page.indices.lowerBound
        let end = page.indices.upperBound
        // Center ordinary ticks over their bars. Keep wide labels inside the
        // plot at larger text sizes, giving the date at each end priority.
        let alignInward = textSize > .large
        Chart {
            ForEach(page.indices, id: \.self) { index in
                marks(index, .fixed(page.barWidth))
            }
        }
        .chartXScale(domain: (Double(first) - 0.5)...(Double(end) - 0.5), range: .plotDimension(padding: 0))
        .chartYScale(domain: .automatic(includesZero: true, dataType: Double.self) { values in
            values.append(maximum)
        })
        .chartXAxis {
            AxisMarks(preset: alignInward ? .automatic : .aligned, values: page.ticks) { value in
                if let index = value.as(Int.self), dates.indices.contains(index) {
                    let isEdge = index == first || index == end - 1
                    let edgeAnchor: UnitPoint = index == first ? .topLeading : .topTrailing
                    gridLine
                    AxisValueLabel(
                        centered: false,
                        anchor: alignInward && isEdge && end - first > 1 ? edgeAnchor : .top,
                        collisionResolution: .greedy(priority: isEdge ? 1 : 0, minimumSpacing: 8),
                        horizontalSpacing: 0, verticalSpacing: 6
                    ) {
                        VStack(spacing: 2) {
                            if plotWidth < 2 * labelWidth {
                                Text(dates[index], format: .dateTime.month(.defaultDigits).day())
                            } else {
                                Text(dates[index], format: .dateTime.month(.abbreviated).day())
                            }
                            if kind == .sessions {
                                Text(dates[index], style: .time)
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(Color.supportingText)
                        .fixedSize()
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks {
                gridLine
                AxisValueLabel(collisionResolution: .greedy(minimumSpacing: 8))
                    .font(.footnote)
                    .foregroundStyle(Color.supportingText)
            }
        }
        .chartYAxisLabel {
            if kind == .sessions {
                Text("Minutes")
                    .font(.footnote)
                    .foregroundStyle(Color.supportingText)
            }
        }
        .chartPlotStyle { plot in
            plot.frame(height: 200)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                    plotWidth = width
                    offset = 0
                }
        }
        .onChange(of: dates.count) { offset = 0 }
        .accessibilityIdentifier(kind == .days ? "chart-daily-totals" : "chart-open-durations")

        if page.indices.count < dates.count {
            let earlier = Button("Earlier", systemImage: "chevron.backward") { offset += 1 }
                .disabled(first == 0)
            let later = Button("Later", systemImage: "chevron.forward") { offset -= 1 }
                .disabled(end == dates.count)
            let position = Text("\(first + 1)–\(end) of \(dates.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Color.supportingText)
            ViewThatFits(in: .horizontal) {
                HStack {
                    earlier
                    Spacer()
                    position
                    Spacer()
                    later
                }
                VStack {
                    position
                    HStack(spacing: 32) {
                        earlier
                        later
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .controlSize(.large)
            .multilineTextAlignment(.center)
        }
    }
}
