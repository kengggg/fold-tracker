import Testing
import UserNotifications
@testable import FoldTracker

struct DailyGoalsTests {
    @Test(arguments: FoldEventType.allCases)
    func clampsGoalLimits(for type: FoldEventType) {
        var goals = DailyGoals.default
        for (input, expected) in [(0, 1), (1, 1), (2, 2), (998, 998), (999, 999), (1_500, 999)] {
            goals.setLimit(input, for: type)
            #expect(goals.limit(for: type) == expected)
            for other in FoldEventType.allCases where other != type {
                #expect(goals.limit(for: other) == DailyGoals.default.limit(for: other))
            }
        }
    }
}

struct GoalAlertPermissionTests {
    @Test func blockedPermissionIncludesThePathFromSettingsHome() {
        let blocked = GoalAlertPermission(.denied)
        #expect(blocked.guidance(alertsEnabled: true).contains("Apps → FoldTracker → Notifications"))
    }

    @Test(arguments: [
        (UNAuthorizationStatus.notDetermined, "Not requested", GoalAlertPermission.Action.request),
        (.denied, "Blocked", .settings),
        (.authorized, "Allowed", nil),
        (.provisional, "Allowed quietly", .settings),
        (.ephemeral, "Allowed temporarily", nil)
    ] as [(UNAuthorizationStatus, String, GoalAlertPermission.Action?)])
    func distinguishesAppPreferenceFromPermission(
        status: UNAuthorizationStatus, title: String, action: GoalAlertPermission.Action?
    ) {
        let permission = GoalAlertPermission(status)
        #expect(permission.title == title)
        #expect(permission.action == action)
        #expect(permission.guidance(alertsEnabled: false) == "Goal alerts are off in FoldTracker.")
        #expect(permission.guidance(alertsEnabled: true) != permission.guidance(alertsEnabled: false))
    }
}
