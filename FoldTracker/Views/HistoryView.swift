import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \FoldEvent.timestamp, order: .reverse) private var events: [FoldEvent]
    let showToday: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if events.isEmpty {
                    HistoryMessage(
                        title: "No events yet",
                        guidance: "In Today, tap Open, Close, or Unlock.",
                        systemImage: "tray",
                        showToday: showToday
                    )
                } else {
                    HistoryList(events: events)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("History")
        }
    }
}

private struct HistoryList: View {
    let events: [FoldEvent]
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
        let days = grouped
        VStack(spacing: 0) {
            filterBar

            if days.isEmpty {
                HistoryMessage(
                    title: "No matches",
                    guidance: "Change the filter or tap Show all.",
                    systemImage: "line.3.horizontal.decrease"
                )
            } else {
                List {
                    ForEach(days, id: \.day) { group in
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

private struct HistoryMessage: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: LocalizedStringKey
    let guidance: LocalizedStringKey
    let systemImage: String
    var showToday: (() -> Void)? = nil

    var body: some View {
        ViewThatFits(in: .vertical) {
            content.fixedSize(horizontal: false, vertical: true)
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        VStack(spacing: 16) {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: systemImage)
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(guidance)
                .font(.body)
                .foregroundStyle(Color.primary)
            if let showToday {
                Button(action: showToday) {
                    Text("Go to Today")
                        .font(.headline)
                        .foregroundStyle(Color(.systemBackground))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityHint("Shows the controls for logging an event.")
                .accessibilityIdentifier("history-go-to-today")
            }
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity)
    }
}

private struct HistoryRow: View {
    let event: FoldEvent
    @ScaledMetric private var iconWidth: CGFloat = 28

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: event.type.symbolName)
                .fontWeight(.semibold)
                .foregroundStyle(event.type.tint)
                .accessibilityHidden(true)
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
