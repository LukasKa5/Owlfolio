import SwiftUI

@main
struct DipwiseWatchApp: App {
  @State private var store = WatchTargetStore()

  var body: some Scene {
    WindowGroup {
      ContentView()
        .environment(store)
        .task { store.activate() }
        // Mint on the watch's dark navy, like everywhere Dipwise sits on navy. The asset's light-mode green made
        // the title a murky dark green there.
        .tint(Brand.mint)
    }
  }
}
