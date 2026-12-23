import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \FoldEvent.timestamp, order: .reverse) private var events: [FoldEvent]
    @State private var filter: FoldEventType?

    private var filtered: [FoldEvent] {
        guard let filter else { return events }
        return events.filter { $0.type == filter }
    }

    private var grouped: [(day: Date, events: [FoldEvent])] {
        let calendar = Calendar.current
        let dictionary = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.timestamp) }
        return dictionary.keys.sorted(by: >).map { day in
            (day, dictionary[day] ?? [])
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if events.isEmpty {
                    ContentUnavailableView(
                        "No events yet",
                        systemImage: "tray",
                        description: Text("Log a hinge open, hinge close, or unlock to start the history.")
                    )
                } else {
                    List {
                        ForEach(grouped, id: \.day) { group in
                            Section(Formatters.day.string(from: group.day)) {
                                ForEach(group.events, id: \.id) { event in
                                    HistoryRow(event: event)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("All types") { filter = nil }
                        ForEach(FoldEventType.allCases) { type in
                            Button(type.title) { filter = type }
                        }
                    } label: {
                        Label(filter?.shortTitle ?? "Filter", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityIdentifier("history-filter")
                }
            }
        }
    }
}

private struct HistoryRow: View {
    let event: FoldEvent
    @ScaledMetric private var iconWidth: CGFloat = 28

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: event.type.symbolName)
                .foregroundStyle(event.type.tint)
                .frame(width: iconWidth)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.type.title)
                    .font(.body.weight(.medium))
                Text(Formatters.time.string(from: event.timestamp))
                    .font(.subheadline)
                    .foregroundStyle(Color.supportingText)
            }
            Spacer()
        }
        .accessibilityIdentifier("history-\(event.type.rawValue)")
    }
}
