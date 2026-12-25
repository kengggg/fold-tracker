import SwiftData
import SwiftUI

struct TodayView: View {
    @Binding var showLogControls: Bool
    @State private var scrollPosition = ScrollPosition(idType: String.self)
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FoldEvent.timestamp, order: .reverse) private var events: [FoldEvent]
    @State private var goals = DailyGoalsStore.load()
    @State private var logError: String?

    private var records: [FoldEventRecord] {
        EventAnalytics.records(from: events)
    }

    private var today: DayCount {
        EventAnalytics.counts(for: records, on: .now)
    }

    private var lastHinge: FoldEventType? {
        events.first { $0.type != .deviceUnlock }?.type
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    countGrid
                    logButtons.id("log-now")
                    goalProgress
                }
                .scrollTargetLayout()
                .padding()
            }
            .scrollPosition($scrollPosition)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("FoldTracker")
            .onAppear {
                if showLogControls {
                    scrollPosition.scrollTo(id: "log-now", anchor: .top)
                    showLogControls = false
                }
                goals = DailyGoalsStore.load()
                WidgetSnapshotStore.refresh(from: records)
            }
            .alert("Could not log event", isPresented: Binding(
                get: { logError != nil },
                set: { if !$0 { logError = nil } }
            )) {
                Button("OK", role: .cancel) { logError = nil }
            } message: {
                Text(logError ?? "")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Formatters.day.string(from: .now))
                .font(.subheadline)
                .foregroundStyle(Color.supportingText)
            Text("Today’s fold activity")
                .font(.title2.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var countGrid: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { countCards }
            VStack(spacing: 12) { countCards }
        }
    }

    private var countCards: some View {
        ForEach(FoldEventType.allCases) { type in
            CountCard(type: type, count: today.count(for: type), goal: goals.limit(for: type))
        }
    }

    private var logButtons: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Log now")
                .font(.headline)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { logActions }
                VStack(spacing: 10) { logActions }
            }
            if let session = EventAnalytics.openSessions(from: records).last,
               Calendar.current.isDateInToday(session.closedAt) {
                completedSession(session)
            }
            Text(logGuidance)
                .font(.subheadline)
                .foregroundStyle(Color.supportingText)
                .accessibilityIdentifier("log-guidance")
        }
        .padding()
        .groupedCard()
    }

    private var logGuidance: String {
        switch HingeState.shared.posture {
        case .open:
            lastHinge == .hingeOpen
                ? "Open logged. Fold and log Close to see the duration."
                : "The hinge is open. Log Open here or with Shortcuts."
        case .closed:
            lastHinge == .hingeClose
                ? "Unfold to log Open."
                : "The hinge is closed. Log Close here or with Shortcuts."
        case .unknown:
            lastHinge == .hingeOpen
                ? "Open logged. Log Close to see the duration."
                : "Log Open and then Close here or with Shortcuts to see the duration."
        }
    }

    private var logActions: some View {
        ForEach(FoldEventType.allCases) { type in
            let disabled = HingeState.shared.rejection(for: type, after: lastHinge) != nil
            Button {
                log(type)
            } label: {
                Label(type.shortTitle, systemImage: type.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(disabled ? Color.primary : Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(type.cardTint)
            .disabled(disabled)
            .accessibilityIdentifier("log-\(type.rawValue)")
        }
    }

    private func completedSession(_ session: OpenSession) -> some View {
        let title = Text("Last completed session").font(.subheadline.weight(.medium))
        let elapsed = Text(Formatters.duration(session.duration)).font(.headline.monospacedDigit())
        return VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    elapsed
                }
                VStack(alignment: .leading, spacing: 2) {
                    title
                    elapsed
                }
            }
            Text("Closed at \(session.closedAt, style: .time)")
                .font(.footnote)
                .foregroundStyle(Color.supportingText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("last-completed-session")
    }

    private var goalProgress: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Daily goals")
                .font(.headline)
            ForEach(FoldEventType.allCases) { type in
                GoalRow(type: type, count: today.count(for: type), goal: goals.limit(for: type))
            }
        }
        .padding()
        .groupedCard()
    }

    private func log(_ type: FoldEventType) {
        do {
            try EventStore.append(type, container: modelContext.container)
        } catch {
            logError = error.localizedDescription
        }
    }
}

private struct CountCard: View {
    let type: FoldEventType
    let count: Int
    let goal: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: type.symbolName)
                .font(.headline)
                .foregroundStyle(type.cardTint)
                .accessibilityHidden(true)
            Text("\(count)")
                .font(.title.weight(.bold))
                .monospacedDigit()
            Text(type.shortTitle)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.supportingText)
            Text("Goal \(goal)")
                .font(.footnote)
                .foregroundStyle(Color.supportingText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .groupedCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("count-\(type.rawValue)")
        .accessibilityLabel("\(type.title) \(count)")
    }
}

private struct GoalRow: View {
    @ScaledMetric private var iconWidth: CGFloat = 24
    let type: FoldEventType
    let count: Int
    let goal: Int

    var body: some View {
        let title = HStack(spacing: 8) {
            Image(systemName: type.symbolName)
                .fontWeight(.semibold)
                .foregroundStyle(type.cardTint)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            Text(type.title)
                .fixedSize(horizontal: false, vertical: true)
        }
        let progress = Text("\(count)/\(goal)")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(Color.supportingText)

        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    progress
                }
                VStack(alignment: .leading, spacing: 4) {
                    title
                    progress
                }
            }
            ProgressView(value: min(Double(count) / Double(max(goal, 1)), 1))
                .tint(count >= goal ? .orange : type.cardTint)
        }
    }
}
