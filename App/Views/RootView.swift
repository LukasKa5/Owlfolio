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
  @Environment(SubscriptionManager.self) private var subscription
  @State private var showsSplash = true
  @State private var showsProInvitation = false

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
    .overlay { ToastOverlay(center: ToastCenter.shared) }
    .overlay {
      // Shown once per launch, over the app so it can load underneath.
      if showsSplash {
        SplashView {
          withAnimation(.easeOut(duration: 0.3)) { showsSplash = false }
        }
        .transition(.opacity)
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
    // Now and then, right after opening the app, the Pro offer, on the schedule in ProInvitation.
    .task(id: scenePhase) {
      guard scenePhase == .active, hasCompletedOnboarding else { return }
      ProInvitation.noteOpen()
      try? await Task.sleep(for: .seconds(2.5))
      guard !Task.isCancelled, ProInvitation.isDue(isPro: subscription.isPro) else { return }
      ProInvitation.noteShown()
      showsProInvitation = true
    }
    .dipwiseSheet(isPresented: $showsProInvitation) { PaywallView() }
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
