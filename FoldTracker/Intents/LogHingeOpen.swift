import AppIntents
import Foundation

struct LogHingeOpen: AppIntent {
    static let title: LocalizedStringResource = "Log Hinge Open"
    static let description = IntentDescription("Append a hinge-open event to FoldTracker.")
    static let openAppWhenRun = false
    static let isDiscoverable = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try EventStore.append(.hingeOpen)
        return .result(dialog: "Logged hinge open.")
    }
}
