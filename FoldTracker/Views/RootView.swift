import SwiftData
import SwiftUI

extension Color {
    static let supportingText = Color(uiColor: UIColor { traits in
        UIColor.label.resolvedColor(with: traits)
            .withAlphaComponent(traits.accessibilityContrast == .high ? 1 : 0.75)
    })
}

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Today", systemImage: "sun.max.fill") {
                TodayView()
            }
            Tab("History", systemImage: "list.bullet.rectangle") {
                HistoryView()
            }
            Tab("Charts", systemImage: "chart.bar.xaxis") {
                ChartsView()
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                SettingsView()
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(try! Persistence.makeContainer(inMemory: true))
}
