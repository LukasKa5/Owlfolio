import SwiftData
import StoreKit
import SwiftUI

struct RootView: View {
  @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
  @AppStorage("appearanceMode") private var appearance: AppearanceMode = .system
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.modelContext) private var modelContext
  @Environment(QuoteStore.self) private var quotes
  @Environment(Router.self) private var router
  @Environment(FlockService.self) private var flock
  @State private var showsSplash = true
  @State private var settles = false

  var body: some View {
    #if DEBUG
    if let scene = MarketingSceneView.requestedScene {
      MarketingSceneView(scene: scene)
    } else {
      app
    }
    #else
    app
    #endif
  }

  private var app: some View {
    Group {
      if hasCompletedOnboarding {
        MainTabView()
      } else {
        OnboardingView {
          withAnimation(.smooth) { hasCompletedOnboarding = true }
        }
      }
    }
    // The app settles from slightly closer as Dippy opens into it.
    .scaleEffect(settles ? 1 : 1.06)
    .overlay { ToastOverlay(center: ToastCenter.shared) }
    .overlay {
      // Shown once per launch, over the app so it can load underneath.
      if showsSplash {
        SplashView {
          withAnimation(.smooth(duration: 0.5)) { settles = true }
        } onFinish: {
          settles = true
          showsSplash = false
        }
      }
    }
    .tint(Palette.green)
    .fontDesign(.rounded)
    .preferredColorScheme(appearance.colorScheme)
    #if os(macOS)
    // A Mac sheet's title and button bars come from its window, which only follows the app's appearance.
    .onChange(of: appearance, initial: true) { _, mode in
      NSApp.appearance = mode.colorScheme.map { NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) } ?? nil
    }
    #endif
    .onOpenURL { router.handle(url: $0) }
    .task(id: scenePhase) {
      // Keep prices fresh while the app is open.
      guard scenePhase == .active else { return }
      while !Task.isCancelled {
        await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock)
        // Prices don't move while the market is shut, so there's no reason to keep the app busy.
        try? await Task.sleep(for: .seconds(MarketClock.isOpen() ? 60 : 900))
      }
    }
  }
}
