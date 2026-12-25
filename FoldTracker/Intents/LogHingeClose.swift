import AppIntents
import Foundation

struct LogHingeClose: AppIntent {
    static let title: LocalizedStringResource = "Log Hinge Close"
    static let description = IntentDescription("Append a hinge-close event to FoldTracker.")
    static let openAppWhenRun = false
    static let isDiscoverable = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let logged = try await EventStore.append(.hingeClose)
        return .result(dialog: logged ? "Logged hinge close." : "Close was already logged.")
    }
}
