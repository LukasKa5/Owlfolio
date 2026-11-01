import Foundation
import Observation
import UserNotifications

/// Earnings for the user's stocks, from the quote server, kept between launches. Without a server, release builds
/// simply show none, and development builds show examples so the screens can be checked.
@MainActor
@Observable
final class EarningsStore {
  static let shared = EarningsStore()
  private(set) var histories: [String: EarningsHistory] = [:]
  private static let cacheKey = "earnings.cache"
  private var loadedAt: [String: Date] = [:]

  init() {
    if let data = UserDefaults.standard.data(forKey: Self.cacheKey),
       let stored = try? Self.decoder.decode([String: EarningsHistory].self, from: data) {
      histories = stored
    }
  }

  private static let decoder: JSONDecoder = {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
  }()

  func load(symbols: [String]) async {
    for symbol in symbols where !symbol.hasPrefix("^") {
      if let last = loadedAt[symbol], Date.now.timeIntervalSince(last) < 6 * 3600 { continue }
      loadedAt[symbol] = .now
      if let history = await fetch(symbol) { histories[symbol] = history }
    }
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    if let data = try? encoder.encode(histories) { UserDefaults.standard.set(data, forKey: Self.cacheKey) }
    await scheduleReminders()
  }

  private func fetch(_ symbol: String) async -> EarningsHistory? {
    if let base = MarketData.proxyURL {
      var components = URLComponents(url: base.appending(path: "earnings"), resolvingAgainstBaseURL: false)
      components?.queryItems = [URLQueryItem(name: "symbol", value: symbol)]
      guard let url = components?.url, let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
      return try? Self.decoder.decode(EarningsHistory.self, from: data)
    }
    #if DEBUG
    return Self.example(symbol)
    #else
    return nil
    #endif
  }

  /// The evening before each report, once per report.
  private func scheduleReminders() async {
    let center = UNUserNotificationCenter.current()
    let calendar = Calendar.current
    for (symbol, history) in histories {
      guard let next = history.next(), let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0,
                                                                   of: calendar.date(byAdding: .day, value: -1, to: next.date) ?? next.date),
            evening > .now else { continue }
      let content = UNMutableNotificationContent()
      content.title = String(localized: "\(symbol) reports tomorrow")
      content.body = String(localized: "See what's expected, and how it reacted last time.")
      content.sound = .default
      content.userInfo = ["symbol": symbol]
      let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: evening)
      let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
      try? await center.add(UNNotificationRequest(identifier: "earnings-\(symbol)", content: content, trigger: trigger))
    }
  }

  #if DEBUG
  /// Believable example history for development, the same for a symbol every time.
  static func example(_ symbol: String, now: Date = QuoteService.marketingDate ?? .now) -> EarningsHistory {
    let seed = symbol.unicodeScalars.reduce(0) { $0 + Int($1.value) }
    let base = 0.8 + Double(seed % 30) / 10
    let calendar = Calendar.current
    let nextDay = calendar.date(byAdding: .day, value: 3 + seed % 20, to: now) ?? now
    var reports = [EarningsReport(date: nextDay, time: "After Hours", estimate: base * 1.08, actual: nil)]
    for quarter in 1...8 {
      let date = calendar.date(byAdding: .day, value: -91 * quarter, to: nextDay) ?? now
      let estimate = base * (1 - Double(quarter) * 0.03)
      let surprise = sin(Double(seed + quarter * 3)) * 0.05 + 0.02
      reports.append(EarningsReport(date: date, time: "After Hours", estimate: estimate, actual: estimate * (1 + surprise)))
    }
    return EarningsHistory(reports: reports)
  }
  #endif
}
