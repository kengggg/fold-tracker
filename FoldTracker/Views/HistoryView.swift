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
            VStack(spacing: 0) {
                filterBar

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
                    .id(filter)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("History")
        }
    }

    private var filterBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text("Filter")
                filterMenu
                Spacer(minLength: 0)
                showAllButton
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Filter")
                    Spacer()
                    showAllButton
                }
                filterMenu
            }
        }
        .font(.subheadline.weight(.medium))
        .padding(.horizontal, 20)
        .padding(.vertical, 4)
    }

    private var filterMenu: some View {
        let selection = filter?.title ?? "All events"
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Menu {
            Picker("Filter events", selection: $filter) {
                Text("All events").tag(nil as FoldEventType?)
                ForEach(FoldEventType.allCases) { type in
                    Text(type.title).tag(type)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selection)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.bold))
                    .imageScale(.small)
                    .foregroundStyle(.tint)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(Color(.secondarySystemGroupedBackground), in: shape)
            .overlay {
                if filter != nil {
                    shape.strokeBorder(.tint, lineWidth: 1.5)
                }
            }
        }
        .accessibilityLabel("Filter events")
        .accessibilityValue(selection)
        .accessibilityIdentifier("history-filter")
    }

    @ViewBuilder
    private var showAllButton: some View {
        if filter != nil {
            Button {
                filter = nil
            } label: {
                Text("Show all")
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Show all events")
            .accessibilityHint("Clears the event filter.")
            .accessibilityIdentifier("history-clear-filter")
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
