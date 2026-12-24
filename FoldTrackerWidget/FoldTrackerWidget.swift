import SwiftUI
import WidgetKit

struct FoldTrackerEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct FoldTrackerProvider: TimelineProvider {
    func placeholder(in context: Context) -> FoldTrackerEntry {
        FoldTrackerEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (FoldTrackerEntry) -> Void) {
        completion(FoldTrackerEntry(date: .now, snapshot: loadSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FoldTrackerEntry>) -> Void) {
        let snapshot = loadSnapshot()
        let entry = FoldTrackerEntry(date: .now, snapshot: snapshot)
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: .now) ?? .now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadSnapshot() -> WidgetSnapshot {
        if let records = try? EventStore.fetchRecords() {
            WidgetSnapshotStore.refresh(from: records)
        }
        return WidgetSnapshotStore.load()
    }
}

struct FoldTrackerWidget: Widget {
    let kind = "FoldTrackerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FoldTrackerProvider()) { entry in
            FoldTrackerWidgetView(entry: entry)
        }
        .configurationDisplayName("FoldTracker")
        .description("Today’s hinge opens, closes, and unlocks.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

struct FoldTrackerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FoldTrackerEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallHome
            case .systemMedium:
                mediumHome
            case .accessoryCircular:
                circularLock
            case .accessoryRectangular:
                rectangularLock
            case .accessoryInline:
                inlineLock
            default:
                smallHome
            }
        }
        .containerBackground(for: .widget) {
            switch family {
            case .accessoryCircular, .accessoryRectangular, .accessoryInline:
                Color.clear
            default:
                Color("WidgetBackground")
            }
        }
    }

    private var smallHome: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Today")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
            metrics
            Text(entry.snapshot.isCurrentlyOpen ? "Hinge open" : "Hinge closed")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
        }
        .foregroundStyle(.white)
    }

    private var mediumHome: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("FoldTracker")
                    .font(.headline)
                Text(entry.snapshot.isCurrentlyOpen ? "Currently open" : "Currently closed")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Text(entry.date, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                metrics
            }
        }
        .foregroundStyle(.white)
    }

    private var circularLock: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                Text("\(entry.snapshot.today.hingeOpen)")
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                Text("opens")
                    .font(.caption2)
            }
            .padding(4)
        }
        .widgetAccentable()
    }

    private var rectangularLock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("FoldTracker")
                .font(.caption.weight(.semibold))
            Text("Open \(entry.snapshot.today.hingeOpen) · Close \(entry.snapshot.today.hingeClose)")
                .font(.caption2)
            Text("Unlock \(entry.snapshot.today.deviceUnlock)")
                .font(.caption2)
        }
        .widgetAccentable()
    }

    private var inlineLock: some View {
        Text("Open \(entry.snapshot.today.hingeOpen) · Close \(entry.snapshot.today.hingeClose) · Unlock \(entry.snapshot.today.deviceUnlock)")
            .widgetAccentable()
    }

    @ScaledMetric(relativeTo: .caption) private var metricIconWidth: CGFloat = 16

    private var metrics: some View {
        ForEach(FoldEventType.allCases) { type in
            HStack(spacing: 4) {
                Image(systemName: type.symbolName)
                    .font(.caption.weight(.semibold))
                    .frame(width: metricIconWidth)
                    .accessibilityHidden(true)
                Text(type.shortTitle)
                    .font(.caption)
                Spacer(minLength: 0)
                Text("\(entry.snapshot.today.count(for: type))")
                    .font(.headline.monospacedDigit())
            }
            .frame(maxHeight: .infinity)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityElement(children: .combine)
        }
    }
}

private extension WidgetSnapshot {
    static let placeholder = WidgetSnapshot(
        generatedAt: .now,
        today: DayCount(day: Calendar.current.startOfDay(for: .now), hingeOpen: 6, hingeClose: 5, deviceUnlock: 11),
        isCurrentlyOpen: true,
        currentOpenStartedAt: .now.addingTimeInterval(-480),
        goals: .default
    )
}

@main
struct FoldTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        FoldTrackerWidget()
    }
}
