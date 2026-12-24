import SwiftData
import SwiftUI

extension Color {
    static let supportingText = Color(uiColor: UIColor { traits in
        UIColor.label.resolvedColor(with: traits)
            .withAlphaComponent(traits.accessibilityContrast == .high ? 1 : 0.75)
    })
}

struct RootView: View {
    private enum AppTab: Hashable {
        case today, history, charts, settings
    }

    @State private var selection: AppTab = .today
    @State private var showLogControls = false

    var body: some View {
        if #available(iOS 27.1, *) {
            // Keep destination names visible and leave the full folded width for content.
            tabs.toolbarVerticalBehavior(.disabled)
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView(selection: $selection) {
            Tab("Today", systemImage: "house.fill", value: AppTab.today) {
                TodayView(showLogControls: $showLogControls)
            }
            Tab("History", systemImage: "list.bullet.rectangle", value: AppTab.history) {
                HistoryView {
                    showLogControls = true
                    selection = .today
                }
            }
            Tab("Charts", systemImage: "chart.bar.xaxis", value: AppTab.charts) {
                ChartsView()
            }
            Tab("Settings", systemImage: "gearshape.fill", value: AppTab.settings) {
                SettingsView()
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(try! Persistence.makeContainer(inMemory: true))
}
