import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Query(sort: \FoldEvent.timestamp, order: .forward) private var events: [FoldEvent]

    @State private var goals = DailyGoalsStore.load()
    @State private var permission: GoalAlertPermission?
    @State private var exportDocument: ExportFile?
    @State private var exportError: String?
    @State private var confirmClear = false

    private var records: [FoldEventRecord] {
        EventAnalytics.records(from: events)
    }

    var body: some View {
        NavigationStack {
            Form {
                goalsSection
                notificationsSection
                exportSection
                dataSection
                aboutSection
            }
            .navigationTitle("Settings")
            .onAppear {
                goals = DailyGoalsStore.load()
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                let status = await GoalNotifier.authorizationStatus()
                guard !Task.isCancelled else { return }
                permission = GoalAlertPermission(status)
            }
            .fileExporter(
                isPresented: Binding(
                    get: { exportDocument != nil },
                    set: { if !$0 { exportDocument = nil } }
                ),
                document: exportDocument,
                contentType: exportDocument?.contentType ?? .json,
                defaultFilename: exportDocument?.filename ?? "FoldTracker"
            ) { result in
                if case .failure(let error) = result {
                    exportError = error.localizedDescription
                }
                exportDocument = nil
            }
            .alert("Export failed", isPresented: Binding(
                get: { exportError != nil },
                set: { if !$0 { exportError = nil } }
            )) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
            .confirmationDialog("Delete every logged event?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Delete All Events", role: .destructive) {
                    try? EventStore.deleteAll(container: modelContext.container)
                }
            }
        }
    }

    private var goalsSection: some View {
        Section {
            ForEach(FoldEventType.allCases) { type in
                GoalStepper(type: type, value: Binding(
                    get: { goals.limit(for: type) },
                    set: { newValue in
                        goals.setLimit(newValue, for: type)
                        persistGoals()
                    }
                ))
            }
        } header: {
            Text("Daily goals").foregroundStyle(Color.supportingText)
        }
    }

    private var notificationsSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { goals.notificationsEnabled },
                set: { enabled in
                    goals.notificationsEnabled = enabled
                    persistGoals()
                    if enabled {
                        Task { await enableNotifications() }
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("App preference")
                        .font(.subheadline)
                        .foregroundStyle(Color.supportingText)
                    Text("Daily goal alerts")
                }
            }
            .accessibilityLabel("Daily goal alerts in FoldTracker")
            .accessibilityIdentifier("goal-notifications-toggle")

            if let permission {
                VStack(alignment: .leading, spacing: 4) {
                    Text("iOS permission")
                        .font(.subheadline)
                        .foregroundStyle(Color.supportingText)
                    Text(permission.title)
                        .font(.headline)
                    Text(permission.guidance(alertsEnabled: goals.notificationsEnabled))
                        .font(.subheadline)
                        .foregroundStyle(Color.supportingText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("notification-permission")

                switch permission.action {
                case .request:
                    Button("Request permission") {
                        Task { await enableNotifications() }
                    }
                    .accessibilityHint("Asks iOS to allow notifications from FoldTracker.")
                    .accessibilityIdentifier("request-notifications")
                case .settings:
                    Button("Open iOS Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .accessibilityHint("In Settings, choose Apps, FoldTracker, then Notifications.")
                    .accessibilityIdentifier("open-notification-settings")
                case nil:
                    EmptyView()
                }
            } else {
                Text("Checking iOS permission…")
            }
        } header: {
            Text("Notifications").foregroundStyle(Color.supportingText)
        }
    }

    private var exportSection: some View {
        Section {
            if events.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("No events to export")
                        .font(.headline)
                    Text("Log an event in Today to enable export and sharing.")
                        .font(.subheadline)
                        .foregroundStyle(Color.supportingText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("export-empty")
            }

            Group {
                Button(action: exportJSON) {
                    Label("Export JSON", systemImage: "doc.badge.arrow.up")
                }
                .accessibilityIdentifier("export-json")

                Button(action: exportCSV) {
                    Label("Export CSV", systemImage: "doc.badge.arrow.up")
                }
                .accessibilityIdentifier("export-csv")

                ShareLink(
                    item: jsonShareURL(),
                    preview: SharePreview("FoldTracker JSON", image: Image(systemName: "doc"))
                ) {
                    Label("Share JSON", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("share-json")

                ShareLink(
                    item: csvShareURL(),
                    preview: SharePreview("FoldTracker CSV", image: Image(systemName: "tablecells"))
                ) {
                    Label("Share CSV", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("share-csv")
            }
            .buttonStyle(ExportActionStyle())
            .disabled(events.isEmpty)
            .accessibilityHint(events.isEmpty ? "Log an event in Today first." : "")
        } header: {
            Text("Export").foregroundStyle(Color.supportingText)
        }
    }

    private var dataSection: some View {
        Section("Data") {
            LabeledContent("Stored events", value: "\(events.count)")
            Button("Load sample history") {
                try? EventStore.seedSampleData(container: modelContext.container)
            }
            .accessibilityIdentifier("load-sample-data")
            Button("Delete all events", role: .destructive) {
                confirmClear = true
            }
        }
    }

    private var aboutSection: some View {
        Section("Shortcuts") {
            Text("Create automations that run Log Hinge Open, Log Hinge Close, and Log Unlock. Exact setup steps are in the project README.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func persistGoals() {
        DailyGoalsStore.save(goals)
        WidgetSnapshotStore.refresh(from: records)
    }

    private func enableNotifications() async {
        var status = await GoalNotifier.authorizationStatus()
        if status == .notDetermined {
            _ = await GoalNotifier.requestAuthorization()
            status = await GoalNotifier.authorizationStatus()
        }
        permission = GoalAlertPermission(status)
        if status == .authorized || status == .provisional || status == .ephemeral {
            GoalNotifier.evaluate(records: records)
        }
    }

    private func exportJSON() {
        do {
            let data = try EventExport.jsonData(from: records)
            exportDocument = ExportFile(
                data: data,
                filename: EventExport.fileName(extension: "json"),
                contentType: .json
            )
        } catch {
            exportError = error.localizedDescription
        }
    }

    private func exportCSV() {
        let data = EventExport.csvData(from: records)
        exportDocument = ExportFile(
            data: data,
            filename: EventExport.fileName(extension: "csv"),
            contentType: .commaSeparatedText
        )
    }

    private func jsonShareURL() -> URL {
        writeTemp(data: (try? EventExport.jsonData(from: records)) ?? Data(), name: EventExport.fileName(extension: "json"))
    }

    private func csvShareURL() -> URL {
        writeTemp(data: EventExport.csvData(from: records), name: EventExport.fileName(extension: "csv"))
    }

    private func writeTemp(data: Data, name: String) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? data.write(to: url, options: .atomic)
        return url
    }
}

// Keep disabled actions readable without the form's additional dimming.
private struct ExportActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color.accentColor : Color.primary.opacity(contrast == .increased ? 0.8 : 0.62))
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct GoalAlertPermission {
    enum Action { case request, settings }

    let title: String
    let action: Action?
    private let enabledGuidance: String

    init(_ status: UNAuthorizationStatus) {
        switch status {
        case .notDetermined:
            title = "Not requested"
            action = .request
            enabledGuidance = "Allow notifications to get goal alerts."
        case .denied:
            title = "Blocked"
            action = .settings
            enabledGuidance = "Allow alerts in Settings → Apps → FoldTracker → Notifications."
        case .authorized:
            title = "Allowed"
            action = nil
            enabledGuidance = "You can get alerts when you reach a goal."
        case .provisional:
            title = "Allowed quietly"
            action = .settings
            enabledGuidance = "Goal alerts go to Notification Center without a sound or banner."
        case .ephemeral:
            title = "Allowed temporarily"
            action = nil
            enabledGuidance = "Goal alerts are available for a limited time."
        @unknown default:
            title = "Unknown"
            action = .settings
            enabledGuidance = "Check notification access in iOS Settings."
        }
    }

    func guidance(alertsEnabled: Bool) -> String {
        alertsEnabled ? enabledGuidance : "Goal alerts are off in FoldTracker."
    }
}

private struct GoalStepper: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var symbolSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var valueWidth: CGFloat = 36
    let type: FoldEventType
    @Binding var value: Int

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                title
                Spacer(minLength: 0)
                controls
            }
            VStack(alignment: .leading, spacing: 8) {
                title
                controls
            }
        }
    }

    @ViewBuilder private var title: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                Text(type.title)
            } else {
                Label(type.title, systemImage: type.symbolName)
            }
        }
        .accessibilityHidden(true)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            stepButton(increase: false)
            Text(value, format: .number)
                .fontWeight(.semibold)
                .monospacedDigit()
                .frame(minWidth: valueWidth)
                .accessibilityLabel(type.title)
                .accessibilityValue(Text(value, format: .number))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: step(by: 1)
                    case .decrement: step(by: -1)
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("goal-\(type.rawValue)")
            stepButton(increase: true)
        }
    }

    private func stepButton(increase: Bool) -> some View {
        let delta = increase ? 1 : -1
        return Button {
            step(by: delta)
        } label: {
            Image(systemName: increase ? "plus" : "minus")
                .font(.body.weight(.semibold))
                .imageScale(.small)
                .frame(width: max(48, symbolSize), height: max(44, symbolSize))
                .background(Color(.tertiarySystemFill), in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(!DailyGoals.limitRange.contains(value + delta))
        .accessibilityLabel(increase ? "Increase \(type.title) goal" : "Decrease \(type.title) goal")
        .accessibilityValue(Text(value, format: .number))
        .accessibilityIdentifier("goal-\(type.rawValue)-\(increase ? "Increment" : "Decrement")")
    }

    private func step(by delta: Int) {
        let next = value + delta
        if DailyGoals.limitRange.contains(next) {
            value = next
        }
    }
}

struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }

    var data: Data
    var filename: String
    var contentType: UTType

    init(data: Data, filename: String, contentType: UTType) {
        self.data = data
        self.filename = filename
        self.contentType = contentType
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        filename = "FoldTracker"
        contentType = configuration.contentType
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
