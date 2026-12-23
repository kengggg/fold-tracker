import AppIntents

struct FoldTrackerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogHingeOpen(),
            phrases: [
                "Log hinge open in \(.applicationName)",
                "Record fold open in \(.applicationName)"
            ],
            shortTitle: "Log Hinge Open",
            systemImageName: "laptopcomputer.and.iphone"
        )
        AppShortcut(
            intent: LogHingeClose(),
            phrases: [
                "Log hinge close in \(.applicationName)",
                "Record fold close in \(.applicationName)"
            ],
            shortTitle: "Log Hinge Close",
            systemImageName: "iphone"
        )
        AppShortcut(
            intent: LogUnlock(),
            phrases: [
                "Log unlock in \(.applicationName)",
                "Record unlock in \(.applicationName)"
            ],
            shortTitle: "Log Unlock",
            systemImageName: "lock.open.fill"
        )
    }
}
