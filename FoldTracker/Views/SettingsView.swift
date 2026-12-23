import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FoldEvent.timestamp, order: .forward) private var events: [FoldEvent]

    @State private var goals = DailyGoalsStore.load()
    @State private var notificationStatus = "Not requested"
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
                Task { notificationStatus = await GoalNotifier.authorizationLabel() }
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
        Section("Daily goals") {
            ForEach(FoldEventType.allCases) { type in
                Stepper(value: Binding(
                    get: { goals.limit(for: type) },
                    set: { newValue in
                        goals.setLimit(newValue, for: type)
                        persistGoals()
                    }
                ), in: 1...999) {
                    Label("\(type.title): \(goals.limit(for: type))", systemImage: type.symbolName)
                }
                .accessibilityIdentifier("goal-\(type.rawValue)")
            }
        }
    }

    private var notificationsSection: some View {
        Section("Notifications") {
            Toggle("Notify when a daily goal is reached", isOn: Binding(
                get: { goals.notificationsEnabled },
                set: { enabled in
                    goals.notificationsEnabled = enabled
                    persistGoals()
                    if enabled {
                        Task { await enableNotifications() }
                    }
                }
            ))
            .accessibilityIdentifier("goal-notifications-toggle")

            Button("Request notification permission") {
                Task { await enableNotifications() }
            }
            .accessibilityIdentifier("request-notifications")

            Text(notificationStatus)
                .font(.subheadline)
                .foregroundStyle(Color.supportingText)
        }
    }

    private var exportSection: some View {
        Section("Export") {
            Button("Export JSON") {
                exportJSON()
            }
            .accessibilityIdentifier("export-json")
            .disabled(records.isEmpty)

            Button("Export CSV") {
                exportCSV()
            }
            .accessibilityIdentifier("export-csv")
            .disabled(records.isEmpty)

            ShareLink(
                item: jsonShareURL(),
                preview: SharePreview("FoldTracker JSON", image: Image(systemName: "doc"))
            ) {
                Label("Share JSON", systemImage: "square.and.arrow.up")
            }
            .disabled(records.isEmpty)

            ShareLink(
                item: csvShareURL(),
                preview: SharePreview("FoldTracker CSV", image: Image(systemName: "tablecells"))
            ) {
                Label("Share CSV", systemImage: "square.and.arrow.up")
            }
            .disabled(records.isEmpty)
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
        let granted = await GoalNotifier.requestAuthorization()
        notificationStatus = await GoalNotifier.authorizationLabel()
        if granted {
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
