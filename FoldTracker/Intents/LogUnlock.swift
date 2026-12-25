import AppIntents
import Foundation

struct LogUnlock: AppIntent {
    static let title: LocalizedStringResource = "Log Unlock"
    static let description = IntentDescription("Append a device-unlock event to FoldTracker.")
    static let openAppWhenRun = false
    static let isDiscoverable = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await EventStore.append(.deviceUnlock)
        return .result(dialog: "Logged unlock.")
    }
}
