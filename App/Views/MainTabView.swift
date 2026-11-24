import SwiftUI

struct MainTabView: View {
  @Environment(Router.self) private var router
  @Environment(FlockService.self) private var flock

  var body: some View {
    @Bindable var router = router
    TabView(selection: $router.selectedTab) {
      Tab("Home", systemImage: "house", value: AppTab.home) {
        HomeView()
      }
      Tab("Watchlist", systemImage: "list.bullet", value: AppTab.watchlist) {
        WatchlistView()
      }
      Tab("Alerts", systemImage: "bell", value: AppTab.alerts) {
        AlertsView()
      }
      // The Flock appears once its iCloud backend is connected, so nobody sees an empty tab.
      if flock.isAvailable {
        Tab("Flock", systemImage: "person.3", value: AppTab.flock) {
          FlockView()
        }
      }
      Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
        SettingsView()
      }
    }
    // A sidebar on the Mac and on a roomy iPad; the tab bar on iPhone.
    .tabViewStyle(.sidebarAdaptable)
    // One chevron everywhere: lists and Settings draw the app's own DisclosureChevron instead of the system's fainter one.
    .navigationLinkIndicatorVisibility(.hidden)
    // No blurred band behind the tab bar: content runs cleanly under the floating bar.
    .scrollEdgeEffectHidden(true, for: .bottom)
    .dipwiseSheet(isPresented: $router.showsAskDippy) { AskDippyView() }
    .dipwiseSheet(isPresented: $router.showsPaywall) { PaywallView() }
    .dipwiseSheet(isPresented: $router.showsProgress) { ProgressHubView() }
    #if DEBUG
    .task {
      // Development only: `-cycleTabs` switches tabs every second and logs how long each switch takes to draw, for
      // profiling.
      guard ProcessInfo.processInfo.arguments.contains("-cycleTabs") else { return }
      let tabs: [AppTab] = [.home, .watchlist, .alerts, .flock, .settings]
      var index = 0
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        index = (index + 1) % tabs.count
        let start = ContinuousClock.now
        router.selectedTab = tabs[index]
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(1))
        print("TABSWITCH \(tabs[index]) \(ContinuousClock.now - start)")
      }
    }
    #endif
  }
}

