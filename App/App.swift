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

  /// Stocks, plans and alerts, kept in the user's private iCloud so every device they own shows the same Dipwise.
  /// Debug runs with the demo portfolio stay on the device, so made-up stocks never reach someone's iCloud.
  static let container: ModelContainer = {
    let schema = Schema([Holding.self, PriceAlert.self])
    // UI tests run unsigned, without the iCloud entitlement, and CloudKit stops an app that starts without it.
    // The demo portfolio (debug builds only) stays on the device too, so made-up stocks never reach someone's iCloud.
    let arguments = ProcessInfo.processInfo.arguments
    let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    let localOnly = isTesting || arguments.contains("-localStoreOnly") || arguments.contains("-demoPortfolio")
    let cloud: ModelConfiguration.CloudKitDatabase = localOnly ? .none
      : FlockConfiguration.containerID.map { .private($0) } ?? .none
    if let synced = try? ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: cloud)) {
      return synced
    }
    // Without iCloud (signed out, or restricted), the app keeps working on this device alone.
    do {
      return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
    } catch {
      fatalError("Could not open the Dipwise database: \(error)")
    }
  }()

  var body: some Scene {
    WindowGroup(id: "main") {
      mainContent
        .environment(quotes)
        .environment(subscription)
        .environment(flock)
        .environment(progress)
        .environment(Router.shared)
        .task { subscription.start() }
        #if DEBUG
        .task { DemoPortfolio.install(in: Self.container.mainContext) }
        #endif
        #if os(macOS)
        .frame(minWidth: 860, minHeight: 600)
        .formStyle(.dipwise)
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
    .commands { MacCommands(flockIsAvailable: flock.isAvailable, refresh: refreshNow) }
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
        .environment(flock)
        .modelContainer(Self.container)
    }
    .menuBarExtraStyle(.window)
    #endif
  }
}

extension DipwiseApp {
  @ViewBuilder private var mainContent: some View {
    #if os(macOS) && DEBUG
    // Development only: `-macMenuSnapshot` shows the menu bar's panel in the window, where a snapshot can see it.
    if ProcessInfo.processInfo.arguments.contains("-macMenuSnapshot") {
      MenuBarPortfolio()
    } else {
      RootView()
    }
    #else
    RootView()
    #endif
  }

  #if os(macOS)
  private func refreshNow() {
    Task { await MarketMonitor.refresh(context: Self.container.mainContext, quotes: quotes, flock: flock) }
  }
  #endif
}

#if os(macOS)
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    UNUserNotificationCenter.current().delegate = self
    AlertActions.register()
    PushAlerts.register()
    #if DEBUG
    // Development only: `-macSnapshot` saves the window to Documents, for checking layouts without screen access.
    if ProcessInfo.processInfo.arguments.contains("-macSnapshot") {
      Task { @MainActor in
        try? await Task.sleep(for: .seconds(8))
        // `-macClick 300,200;500,300` clicks those window points in turn, from the top left, to test what they open.
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-macClick"),
           let main = NSApp.windows.first(where: { $0.frame.width > 400 && !$0.className.contains("StatusBar") }) {
          for point in ProcessInfo.processInfo.arguments[index + 1].split(separator: ";") {
            let window = main.attachedSheet ?? main
            let numbers = point.split(separator: ",").compactMap { Double($0) }
            let location = NSPoint(x: numbers[0], y: window.frame.height - numbers[1])
            let click = { (type: NSEvent.EventType) in
              NSEvent.mouseEvent(with: type, location: location, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                 windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            }
            // The release waits in the queue, because lists track the mouse inside the press.
            if let up = click(.leftMouseUp), let down = click(.leftMouseDown) {
              NSApp.postEvent(up, atStart: false)
              window.sendEvent(down)
            }
            try? await Task.sleep(for: .seconds(3))
          }
        }
        try? await Task.sleep(for: .seconds(3))
        let folder = URL.documentsDirectory
        let summary = NSApp.windows.map { "\(type(of: $0)) \($0.frame) visible=\($0.isVisible)" }.joined(separator: "\n")
        try? summary.write(to: folder.appending(path: "mac-windows.txt"), atomically: true, encoding: .utf8)
        let main = NSApp.windows.filter { $0.contentView != nil && !$0.className.contains("StatusBar") }.max { $0.frame.height < $1.frame.height }
        guard let window = main?.attachedSheet ?? main, let view = window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        // The window's own background shows wherever the views are see-through, so put it behind the capture.
        let image = NSImage(size: view.bounds.size)
        image.lockFocus()
        window.effectiveAppearance.performAsCurrentDrawingAppearance {
          window.backgroundColor.setFill()
          NSRect(origin: .zero, size: view.bounds.size).fill()
        }
        rep.draw(in: NSRect(origin: .zero, size: view.bounds.size))
        image.unlockFocus()
        let output = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?.representation(using: .png, properties: [:])
        try? output?.write(to: folder.appending(path: "mac-snapshot.png"))
      }
    }
    #endif
  }

  func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    PushAlerts.didRegister(token: deviceToken)
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
    if await AlertActions.handle(response, context: DipwiseApp.container.mainContext) { return }
    if let symbol = response.notification.request.content.userInfo["symbol"] as? String {
      await MainActor.run { Router.shared.open(symbol: symbol) }
    }
  }
}
#else
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
  func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    AlertActions.register()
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
    if await AlertActions.handle(response, context: DipwiseApp.container.mainContext) { return }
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
