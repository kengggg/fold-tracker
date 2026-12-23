import Testing
@testable import FoldTracker

struct DailyGoalsTests {
    @Test func clampsGoalLimits() {
        var goals = DailyGoals.default
        goals.setLimit(0, for: .hingeOpen)
        goals.setLimit(1_500, for: .deviceUnlock)
        #expect(goals.hingeOpen == 1)
        #expect(goals.deviceUnlock == 999)
    }
}
