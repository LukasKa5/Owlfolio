import Foundation
import SwiftUI
import Observation

enum AppTab: Hashable {
  case home
  case watchlist
  case alerts
  case flock
  case settings
}

/// App-wide navigation state, so notifications and widgets can open a specific stock.
@MainActor
@Observable
final class Router {
  static let shared = Router()

  var selectedTab: AppTab = Router.startTab
  /// Goes up each time the Mac's File > Add Stock is chosen, so Home opens its sheet.
  var addStockRequests = 0
  /// Goes up each time something asks the Alerts tab to open its history, such as Home's fired-alerts row.
  var alertHistoryRequests = 0
  /// Sheets any screen can ask for, such as Dippy's chat taking the user somewhere.
  var showsAskDippy = Router.startSheet == "ask"
  var showsPaywall = false
  var showsProgress = false
  /// The Settings section to scroll to next.
  var settingsSection: SettingsSection?

  /// Development only: `-startTab flock` opens the app on that tab, for checking screens.
  private static var startTab: AppTab {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-startTab"), arguments.indices.contains(index + 1) {
      switch arguments[index + 1] {
      case "watchlist": return .watchlist
      case "alerts": return .alerts
      case "flock": return .flock
      case "settings": return .settings
      default: break
      }
    }
    #endif
    return .home
  }
  /// Everything Home shows, stocks and its own screens alike, on one path. Mixing a path with screens shown by a
  /// flag crashed SwiftUI when a stock was opened from one of those screens, like a position on the Portfolio.
  var homePath = Router.startPath
  /// Logging what the user did after an alert fired, from Home's card or the notification's "Log What I Did".
  var showsBrief = Router.startSheet == "brief"
  /// Development only: `-show brief|progress|plan|income` opens that screen at launch, for screenshots.
  static var startSheet: String? {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-show"), arguments.indices.contains(index + 1) { return arguments[index + 1] }
    #endif
    return nil
  }

  /// Development only: `-openStock NVDA` opens straight onto that stock, for screenshots.
  static var startStock: String? {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-openStock"), arguments.indices.contains(index + 1) {
      return arguments[index + 1]
    }
    #endif
    return nil
  }
  /// Development only: `-startTab portfolio` opens straight onto the Portfolio screen.
  private static var startPath: NavigationPath {
    var path = NavigationPath()
    if let startStock { path.append(startStock) }
    if isDebug && ProcessInfo.processInfo.arguments.contains("portfolio") { path.append(HomeScreen.portfolio) }
    /// Development only: `-startTab profile` opens straight onto the Investor Profile.
    if isDebug && ProcessInfo.processInfo.arguments.contains("profile") { path.append(HomeScreen.profile) }
    if startSheet == "matchup" || startSheet == "benchmark" { path.append(HomeScreen.matchup) }
    // Development only: `-show dip-scanner`, `-show etf-overlap` or `-show tax-loss` opens that screen.
    switch startSheet {
    case "dip-scanner": path.append(HomeScreen.dipScanner)
    case "etf-overlap": path.append(HomeScreen.etfOverlap)
    case "tax-loss": path.append(HomeScreen.taxLoss)
    case "insights": path.append(HomeScreen.insights)
    case "crowd": path.append(CrowdReport(symbol: "NVDA"))
    default: break
    }
    return path
  }

  /// Back to a fresh start, after deleting everything: Home, nothing open on top.
  func reset() {
    selectedTab = .home
    homePath = NavigationPath()
    showsAskDippy = false
    showsPaywall = false
    showsProgress = false
    showsBrief = false
    settingsSection = nil
  }

  /// Opens one of Home's own screens on top of whatever Home shows.
  func show(_ screen: HomeScreen) {
    // Pushed onto Home's stack only once Home is the visible tab: a screen pushed onto a stack that isn't on screen
    // yet can arrive blank.
    guard selectedTab != .home else {
      homePath.append(screen)
      return
    }
    selectedTab = .home
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(350))
      homePath.append(screen)
    }
  }

  private static var isDebug: Bool {
    #if DEBUG
    true
    #else
    false
    #endif
  }

  /// Takes the user where Dippy pointed.
  func perform(_ action: DippyAction) {
    switch action {
    case .home: selectedTab = .home; homePath = NavigationPath()
    case .watchlist: selectedTab = .watchlist
    case .alerts: selectedTab = .alerts
    case .flock: selectedTab = .flock
    case .portfolio: show(.portfolio)
    case .investorProfile: show(.profile)
    case .incomePlanner: show(.income)
    case .dailyBrief: selectedTab = .home; showsBrief = true
    case .progress: showsProgress = true
    case .addStock: selectedTab = .home; addStockRequests += 1
    case .pro: showsPaywall = true
    default:
      selectedTab = .settings
      settingsSection = action.settingsSection
    }
  }

  func open(symbol: String) {
    selectedTab = .home
    homePath = NavigationPath([symbol])
  }

  func handle(url: URL) {
    guard url.scheme == "dipwise" else { return }
    if url.host() == "stock", let symbol = url.pathComponents.dropFirst().first {
      open(symbol: symbol)
    } else if url.host() == "alerts" {
      selectedTab = .alerts
    } else if url.host() == "flock" {
      selectedTab = .flock
    } else if url.host() == "portfolio" {
      selectedTab = .home
      homePath = NavigationPath([HomeScreen.portfolio])
    } else if url.host() == "brief" {
      selectedTab = .home
      showsBrief = true
    }
  }
}

/// Home's own screens, pushed on its path next to stocks.
enum HomeScreen: Hashable {
  case portfolio, profile, income, matchup, insights, dipScanner, etfOverlap, taxLoss
  /// The ETF comparison starting from one fund, the second side left to choose.
  case etfCompare(String)
  /// One of the Flock's top investors.
  case investor(String)
}
