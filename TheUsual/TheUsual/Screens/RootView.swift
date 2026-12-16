import SwiftUI

struct RootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        ZStack {
            switch router.tab {
            case .people: NavigationStack { PeopleListView().tabBarClearance() }
            case .run: NavigationStack { RunView().tabBarClearance() }
            case .places: NavigationStack { PlacesView().tabBarClearance() }
            case .settings: NavigationStack { SettingsView().tabBarClearance() }
            }
        }
        .overlay(alignment: .bottom) {
            FloatingTabBar(selection: $router.tab)
                .background {
                    LinearGradient(colors: [DS.background.opacity(0), DS.background.opacity(0.92), DS.background],
                                   startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.6))
                        .padding(.top, -28)
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        #if DEBUG
        .onAppear {
            // Screenshot helper: `simctl launch <udid> com.debragopka.app -debugTab settings`
            switch UserDefaults.standard.string(forKey: "debugTab") {
            case "run": router.tab = .run
            case "places": router.tab = .places
            case "settings": router.tab = .settings
            default: break
            }
        }
        #endif
    }
}

private struct FloatingTabBar: View {
    @Binding var selection: AppRouter.Tab

    private let items: [(AppRouter.Tab, String, String)] = [
        (.people, "People", "person.2"),
        (.run, "Run", "list.bullet.rectangle"),
        (.places, "Places", "mappin.and.ellipse"),
        (.settings, "Settings", "gearshape"),
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.0) { item in
                let (tab, title, icon) = item
                Button { selection = tab } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icon).font(.system(size: 19, weight: .medium))
                        Text(title).font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(selection == tab ? DS.text : DS.muted)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(selection == tab ? DS.selected : .clear, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(6)
        .background(Color(hex: 0x10203A), in: Capsule())
        .overlay(Capsule().stroke(DS.border))
        .padding(.horizontal, DS.gutter)
        .padding(.bottom, 4)
    }
}

private extension View {
    /// Inset applied inside each NavigationStack; an inset on the stack itself doesn't reach its scroll views.
    func tabBarClearance() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 76) }
    }
}
