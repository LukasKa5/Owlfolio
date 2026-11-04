import SwiftUI

struct MainTabView: View {
  @Environment(Router.self) private var router
  @Environment(FlockService.self) private var flock

  var body: some View {
    @Bindable var router = router
    TabView(selection: $router.selectedTab) {
      Tab("Home", systemImage: "house", value: AppTab.home) {
        HomeView()
          .modifier(TabArrival(isSelected: router.selectedTab == .home))
      }
      Tab("Watchlist", systemImage: "list.bullet", value: AppTab.watchlist) {
        WatchlistView()
          .modifier(TabArrival(isSelected: router.selectedTab == .watchlist))
      }
      Tab("Alerts", systemImage: "bell", value: AppTab.alerts) {
        AlertsView()
          .modifier(TabArrival(isSelected: router.selectedTab == .alerts))
      }
      // The Flock appears once its iCloud backend is connected, so nobody sees an empty tab.
      if flock.isAvailable {
        Tab("Flock", systemImage: "person.3", value: AppTab.flock) {
          FlockView()
          .modifier(TabArrival(isSelected: router.selectedTab == .flock))
        }
      }
      Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
        SettingsView()
          .modifier(TabArrival(isSelected: router.selectedTab == .settings))
      }
    }
    // A sidebar on the Mac and on a roomy iPad; the tab bar on iPhone.
    .tabViewStyle(.sidebarAdaptable)
    // No blurred band behind the tab bar: content runs cleanly under the floating bar.
    .scrollEdgeEffectHidden(true, for: .bottom)
  }
}

/// Switching tabs feels like moving, not cutting: the new tab settles in with a short fade and lift.
private struct TabArrival: ViewModifier {
  var isSelected: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var shown = true

  func body(content: Content) -> some View {
    content
      .opacity(shown ? 1 : 0)
      .offset(y: shown || reduceMotion ? 0 : 10)
      .onChange(of: isSelected) { _, selected in
        guard selected else { return }
        shown = false
        withAnimation(.smooth(duration: 0.35)) { shown = true }
      }
  }
}
