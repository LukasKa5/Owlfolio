import Foundation
import Security
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif
import UserNotifications

/// Server alerts: the user's alerts live on the quote proxy too, which checks them every 15 minutes while markets are
/// open and sends a push when one is reached, instead of waiting for iOS to wake the app. That covers price levels
/// (zones, exact prices, moving averages, Bollinger bands, 52-week levels) and the smart alerts the server can work out
/// from daily history (RSI, big moves and gaps, weekly drops, losing streaks, golden and death crosses, trailing stops).
/// Only MACD, volume, dividend and crowd alerts stay with the app's background refresh. Needs `MarketData.proxyURL` and
/// the push entitlement.
@MainActor
enum PushAlerts {
  private static let tokenKey = "push.deviceToken"
  private static let syncedKey = "push.syncedAlertIDs"
  private static let secretKey = "push.deviceSecret"

  /// A random secret made once per install and sent with every registration, so nobody who learns the push token
  /// can replace or clear this device's alerts on the server.
  private static var deviceSecret: String {
    if let saved = UserDefaults.standard.string(forKey: secretKey) { return saved }
    var bytes = [UInt8](repeating: 0, count: 32)
    _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
    let secret = bytes.map { String(format: "%02x", $0) }.joined()
    UserDefaults.standard.set(secret, forKey: secretKey)
    return secret
  }

  static var isEnabled: Bool { MarketData.proxyURL != nil }

  /// Alerts the proxy watches, so the app doesn't notify about them a second time.
  static var syncedIDs: Set<UUID> {
    Set((UserDefaults.standard.stringArray(forKey: syncedKey) ?? []).compactMap(UUID.init))
  }

  /// Asks iOS for a push token once notifications are allowed. Called at launch and after permission is granted.
  static func register() {
    guard isEnabled else { return }
    Task {
      guard await NotificationManager.authorizationStatus() == .authorized else { return }
      #if canImport(UIKit)
      UIApplication.shared.registerForRemoteNotifications()
      #else
      NSApplication.shared.registerForRemoteNotifications()
      #endif
    }
  }

  static func didRegister(token: Data) {
    UserDefaults.standard.set(token.map { String(format: "%02x", $0) }.joined(), forKey: tokenKey)
    sync(targets: TargetSnapshotStore.loadTargets(), quotes: TargetSnapshotStore.loadQuotes())
  }

  /// Sends the current alerts to the proxy, replacing what it had for this device.
  static func sync(targets: [WatchedTarget], quotes: [String: Quote]) {
    guard isEnabled, let base = MarketData.proxyURL, let token = UserDefaults.standard.string(forKey: tokenKey) else { return }
    let alerts: [ServerAlert] = targets.compactMap { target in
      guard let quote = quotes[target.symbol] else { return nil }
      let text = Self.text(for: target, quote: quote)
      // Smart alerts go with their rule, which the server works out from the same daily history, so they arrive as
      // quickly as price levels instead of waiting for iOS to run the app in the background.
      if let rule = ServerRule(target.rule, price: quote.price) {
        // Today's level goes along too, for alerts that have one: a server that doesn't know the rule yet ignores it
        // and keeps checking that level, as before. One that knows the rule uses the rule.
        let level = target.rule.triggerLevel(for: quote) ?? 0
        return ServerAlert(id: target.id.uuidString, symbol: target.symbol, below: target.rule.triggersBelow, level: max(level, 0),
                           title: text.title, body: text.body, currency: quote.currency, rule: rule)
      }
      guard let level = target.rule.triggerLevel(for: quote), level > 0 else { return nil }
      return ServerAlert(id: target.id.uuidString, symbol: target.symbol, below: target.rule.triggersBelow, level: level,
                         title: text.title, body: text.body, currency: quote.currency)
    }
    UserDefaults.standard.set(alerts.map(\.id), forKey: syncedKey)
    let payload = Registration(token: token, environment: environment, locale: Locale.current.identifier, alerts: alerts)
    var request = URLRequest(url: base.appending(path: "devices"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(deviceSecret, forHTTPHeaderField: "X-Device-Secret")
    request.httpBody = try? JSONEncoder().encode(payload)
    Task { _ = try? await URLSession.shared.data(for: request) }
  }

  /// The request that empties this device's alerts on the server, for Delete All My Data. Made before the wipe,
  /// while the push token and secret are still known, and sent after it.
  static func clearServerRequest() -> URLRequest? {
    guard let base = MarketData.proxyURL, let token = UserDefaults.standard.string(forKey: tokenKey) else { return nil }
    let payload = Registration(token: token, environment: environment, locale: Locale.current.identifier, alerts: [])
    var request = URLRequest(url: base.appending(path: "devices"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(deviceSecret, forHTTPHeaderField: "X-Device-Secret")
    request.httpBody = try? JSONEncoder().encode(payload)
    return request
  }

  /// The notification's words, written on the device in the user's language. `{price}` is filled in by the proxy.
  private static func text(for target: WatchedTarget, quote: Quote) -> (title: String, body: String) {
    let rule = target.rule
    let symbol = target.symbol
    let range = "\(quote.formatted(rule.lower))–\(quote.formatted(rule.upper))"
    switch rule.kind {
    case .buyZone: return (String(localized: "\(symbol) entered your buy zone"), String(localized: "Now {price}, inside \(range)."))
    case .sellZone: return (String(localized: "\(symbol) reached your sell zone"), String(localized: "Now {price}, inside \(range)."))
    case .priceBelow: return (String(localized: "\(symbol) dipped below \(quote.formatted(rule.lower))"), String(localized: "Now {price}. This is the dip you were waiting for."))
    case .priceAbove: return (String(localized: "\(symbol) rose above \(quote.formatted(rule.lower))"), String(localized: "Now {price}. Your target is here."))
    default:
      let summary = rule.summary { quote.formatted($0) }
      return ("\(symbol) · \(rule.kind.title)", String(localized: "Now {price}. \(summary)."))
    }
  }

  /// Sandbox for simulator and development-signed builds, production for TestFlight and the App Store.
  private static var environment: String {
    #if targetEnvironment(simulator)
    return "sandbox"
    #else
    guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
          let data = try? Data(contentsOf: url),
          let text = String(data: data, encoding: .isoLatin1) else { return "production" }
    return text.contains("<key>aps-environment</key>\n\t\t<string>production</string>") ? "production" : "sandbox"
    #endif
  }

  private struct Registration: Encodable {
    var token: String
    var environment: String
    var locale: String
    var alerts: [ServerAlert]
  }

  private struct ServerAlert: Encodable {
    var id: String
    var symbol: String
    var below: Bool
    var level: Double
    var title: String
    var body: String
    var currency: String
    var rule: ServerRule? = nil
  }

  /// A smart alert as the server checks it (`ruleMet` in worker.js). Nil for alerts that are a fixed price level, or
  /// that need data the server doesn't have (volume, dividends, the market comparison, the flock), which the app keeps
  /// checking itself.
  private struct ServerRule: Encodable {
    var kind: String
    var value: Double = 0
    var days: Int = 1
    var peak: Double = 0
    var since: Int = 0

    init?(_ rule: AlertRule, price: Double) {
      switch rule.kind {
      case .dailyMove: kind = "dailyMove"; value = rule.percent
      case .gapMove: kind = "gapMove"; value = rule.percent
      case .weeklyDrop: kind = "weeklyDrop"; value = rule.percent; days = rule.days
      case .losingStreak: kind = "losingStreak"; days = rule.days
      case .rsiOversold: kind = "rsiBelow"; value = rule.level
      case .rsiOverbought: kind = "rsiAbove"; value = rule.level
      case .goldenCross: kind = "goldenCross"
      case .deathCross: kind = "deathCross"
      // Levels that move every day: the server works them out from each day's history, so they stay right while the
      // app is closed, instead of the level they had when the alert was sent.
      case .belowAverage: kind = "belowAverage"; days = rule.averageDays
      case .aboveAverage: kind = "aboveAverage"; days = rule.averageDays
      case .newLow: kind = "newLow"
      case .newHigh: kind = "newHigh"
      case .bollingerLow: kind = "bollingerLow"
      case .bollingerHigh: kind = "bollingerHigh"
      case .macdBullish: kind = "macdBullish"
      case .macdBearish: kind = "macdBearish"
      case .trailingStop:
        // The high so far; the server raises it with every new high close from now on, even while the app is closed.
        kind = "trailingStop"; value = rule.percent; peak = max(rule.peak, price); since = Int(Date.now.timeIntervalSince1970)
      default: return nil
      }
    }
  }
}
