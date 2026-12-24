import SwiftData
import SwiftUI

extension Color {
    static let supportingText = Color(uiColor: UIColor { traits in
        UIColor.label.resolvedColor(with: traits)
            .withAlphaComponent(traits.accessibilityContrast == .high ? 1 : 0.75)
    })
}

extension FoldEventType {
    // Move each event hue toward the system label for marks on cards
    // and for filled buttons with inverse labels.
    var cardTint: Color {
        tint.mix(with: Color(.label), by: 0.25)
    }
}

extension View {
    func groupedCard() -> some View {
        modifier(GroupedCard())
    }
}

private struct GroupedCard: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        content
            .background(Color(.secondarySystemGroupedBackground), in: shape)
            .overlay {
                if contrast == .increased {
                    shape.strokeBorder(Color(.secondaryLabel), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
    }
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
