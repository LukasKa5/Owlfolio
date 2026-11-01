#if os(macOS)
import SwiftUI

/// The menu bar commands and shortcuts Mac users expect.
struct MacCommands: Commands {
  var flockIsAvailable: Bool
  var refresh: () -> Void

  var body: some Commands {
    CommandGroup(replacing: .newItem) {
      Button("Add Stock") {
        Router.shared.selectedTab = .home
        Router.shared.addStockRequests += 1
      }
      .keyboardShortcut("n")
    }
    CommandGroup(replacing: .appSettings) {
      Button("Settings…") { Router.shared.selectedTab = .settings }
        .keyboardShortcut(",")
    }
    CommandGroup(before: .sidebar) {
      Button("Refresh", action: refresh)
        .keyboardShortcut("r")
      Divider()
      Button("Home") { Router.shared.selectedTab = .home }
        .keyboardShortcut("1")
      Button("Watchlist") { Router.shared.selectedTab = .watchlist }
        .keyboardShortcut("2")
      Button("Alerts") { Router.shared.selectedTab = .alerts }
        .keyboardShortcut("3")
      if flockIsAvailable {
        Button("Flock") { Router.shared.selectedTab = .flock }
          .keyboardShortcut("4")
      }
      Divider()
    }
  }
}
#endif
