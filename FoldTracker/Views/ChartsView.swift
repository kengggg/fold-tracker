import Charts
import SwiftData
import SwiftUI

struct ChartsView: View {
    @Query(sort: \FoldEvent.timestamp, order: .forward) private var events: [FoldEvent]
    @State private var rangeDays = 14

    var body: some View {
        let data = ChartData(records: EventAnalytics.records(from: events), days: rangeDays)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Picker("Range", selection: $rangeDays) {
                        Text("7 days").tag(7)
                        Text("14 days").tag(14)
                        Text("30 days").tag(30)
                    }
                    .pickerStyle(.segmented)

                    dailyChart(data.dailyTotals)
                    durationChart(data.sessions)
                    durationSummary(data)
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
                Image(systemName: type.symbolName)
                    .fontWeight(.semibold)
                    .foregroundStyle(type.tint)
                    .accessibilityHidden(true)
                Text(type.title)
            }
        }
    }

    private func dailyChart(_ days: [DayCount]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Daily totals")
                .font(.headline)
            if days.isEmpty {
                Text("No events in the last \(rangeDays) days.")
                if events.isEmpty {
                    Text("Log a hinge open, hinge close, or unlock in Today to see daily totals.")
                        .font(.subheadline)
                        .foregroundStyle(Color.supportingText)
                }
            } else {
                dailyBars(days)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func dailyBars(_ days: [DayCount]) -> some View {
        PagedBarChart(
            dates: days.map(\.day),
            kind: .days,
            values: days.map { Double($0.total) }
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

    private func durationChart(_ sessions: [OpenSession]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Open durations")
                .font(.headline)
            if sessions.isEmpty {
                Text("No sessions started in this range.")
                Text("Log a hinge open and a hinge close to measure duration.")
                    .font(.subheadline)
                    .foregroundStyle(Color.supportingText)
            } else {
                let seconds = sessions.map { $0.duration() }
                Group {
                    if seconds.contains(0) {
                        Text("Sessions are shown in opening order. Dots mark 0s. Time gaps are omitted.")
                    } else {
                        Text("One bar per session in opening order. Time gaps are omitted.")
                    }
                    if sessions.contains(where: \.isOpen) {
                        Text("The latest session is still open and is excluded from the summary.")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.supportingText)

                PagedBarChart(
                    dates: sessions.map(\.openedAt),
                    kind: .sessions,
                    values: seconds.map { $0 / 60 }
                ) { index, width in
                    let session = sessions[index]
                    durationMark(index: index, seconds: seconds[index], width: width)
                        .foregroundStyle(session.isOpen ? Color.orange : FoldEventType.hingeOpen.tint)
                        .accessibilityLabel("Opened \(session.openedAt.formatted(date: .abbreviated, time: .standard))")
                        .accessibilityValue(Formatters.duration(seconds[index]))
                }
                .id(rangeDays)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ChartContentBuilder
    private func durationMark(index: Int, seconds: TimeInterval, width: MarkDimension) -> some ChartContent {
        let x = PlottableValue.value("Session", index)
        let y = PlottableValue.value("Minutes", seconds / 60)
        if seconds == 0 {
            // A zero-height bar would be invisible.
            PointMark(x: x, y: y)
        } else {
            BarMark(x: x, y: y, width: width)
        }
    }

    private func durationSummary(_ data: ChartData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Duration summary")
                .font(.headline)
            summaryRow("Completed sessions", value: "\(data.completedCount)")
            summaryRow("Average open", value: data.average.map(Formatters.duration) ?? "Not available")
            summaryRow("Longest open", value: data.longest.map(Formatters.duration) ?? "Not available")
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func summaryRow(_ label: LocalizedStringKey, value: String) -> some View {
        let measurement = Text(value).foregroundStyle(Color.supportingText)
        return ViewThatFits(in: .horizontal) {
            HStack {
                Text(label)
                Spacer()
                measurement
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                measurement
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct ChartData {
    let dailyTotals: [DayCount]
    let sessions: [OpenSession]
    let completedCount: Int
    let average: TimeInterval?
    let longest: TimeInterval?

    init(records: [FoldEventRecord], days: Int, now: Date = .now, calendar: Calendar = .current) {
        let totals = EventAnalytics.dailyTotals(for: records, days: days, endingOn: now, calendar: calendar)
        // Daily totals include zero-filled days, even for a completely empty range.
        dailyTotals = totals.contains { $0.total > 0 } ? totals : []
        if let start = dailyTotals.first?.day, let end = calendar.dateInterval(of: .day, for: now)?.end {
            sessions = EventAnalytics.openSessions(from: records).filter { start <= $0.openedAt && $0.openedAt < end }
        } else {
            sessions = []
        }
        let completed = sessions.filter { !$0.isOpen }.map { $0.duration() }
        completedCount = completed.count
        average = completed.isEmpty ? nil : completed.reduce(0, +) / Double(completed.count)
        longest = completed.max()
    }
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
    let values: [Double]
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
        .chartYScale(domain: .automatic(includesZero: true, dataType: Double.self) { domain in
            // Keep a real zero-duration mark on a labeled baseline, even when all values are zero.
            let maximum = values.max() ?? 0
            domain.append(maximum == 0 ? 1 : maximum)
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

        if kind == .days && values[page.indices].allSatisfy({ $0 == 0 }) {
            Text("No events on these days.")
                .font(.subheadline)
                .foregroundStyle(Color.supportingText)
        }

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
