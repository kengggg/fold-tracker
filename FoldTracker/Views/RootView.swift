import SwiftData
import SwiftUI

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
