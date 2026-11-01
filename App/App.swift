import SwiftData
import SwiftUI
import UserNotifications

@main
struct DipwiseApp: App {
  #if os(macOS)
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
  #else
  @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
  #endif
  @Environment(\.scenePhase) private var scenePhase
  @State private var quotes = QuoteStore()
  @State private var subscription = SubscriptionManager()
  @State private var flock = FlockService()
  @State private var progress = ProgressStore()

  static let container: ModelContainer = {
    do {
      return try ModelContainer(for: Holding.self, PriceAlert.self)
    } catch {
      fatalError("Could not open the Dipwise database: \(error)")
    }
  }()

  var body: some Scene {
    WindowGroup(id: "main") {
      RootView()
        .environment(quotes)
        .environment(subscription)
        .environment(flock)
        .environment(progress)
        .environment(Router.shared)
        .task { subscription.start() }
        #if DEBUG
        .task { DemoPortfolio.install(in: Self.container.mainContext) }
        #endif
    }
    .modelContainer(Self.container)
    .onChange(of: scenePhase) { _, phase in
      switch phase {
      case .background:
        #if os(iOS)
        BackgroundRefresh.schedule()
        #endif
        OwlWake.shared.appDidEnterBackground()
      case .active:
        OwlWake.shared.appDidBecomeActive()
      default:
        break
      }
    }
    #if os(iOS)
    .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
      await BackgroundRefresh.run(container: DipwiseApp.container)
    }
    #else
    .defaultSize(width: 1180, height: 800)
    .windowToolbarStyle(.unified)
    #endif

    #if os(macOS)
    // The Mac's own way to follow a portfolio: always there, whether the window is open or not.
    MenuBarExtra {
      MenuBarPortfolio()
        .environment(quotes)
        .environment(subscription)
        .environment(flock)
        .environment(progress)
        .environment(Router.shared)
        .modelContainer(Self.container)
    } label: {
      MenuBarLabel()
        .environment(quotes)
        .modelContainer(Self.container)
    }
    .menuBarExtraStyle(.window)
    #endif
  }
}

#if os(macOS)
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    UNUserNotificationCenter.current().delegate = self
    PushAlerts.register()
  }

  func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    PushAlerts.didRegister(token: deviceToken)
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
    if let symbol = response.notification.request.content.userInfo["symbol"] as? String {
      await MainActor.run { Router.shared.open(symbol: symbol) }
    }
  }
}
#else
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
  func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    WatchSync.shared.activate()
    PushAlerts.register()
    return true
  }

  func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    PushAlerts.didRegister(token: deviceToken)
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
    let info = response.notification.request.content.userInfo
    if let symbol = info["symbol"] as? String {
      await MainActor.run { Router.shared.open(symbol: symbol) }
    } else if info["brief"] != nil {
      await MainActor.run {
        Router.shared.selectedTab = .home
        Router.shared.showsBrief = true
      }
    }
  }
}
#endif
