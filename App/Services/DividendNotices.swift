import Foundation
import UserNotifications

/// Dividend news for the stocks someone owns, the two moments dividend investors care about: the day before a stock
/// is expected to go ex-dividend (own it by that day's close to get the next payment), and the day a company raises
/// its dividend. On by default, off in Settings. Each is sent once.
enum DividendNotices {
  static let enabledKey = "notifications.dividends"
  private static let sentKey = "notifications.dividends.sent"

  static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

  /// Schedules tomorrow's ex-dividend reminders and posts any new raise, for every owned stock.
  @MainActor
  static func check(holdings: [Holding], quotes: [String: Quote]) async {
    guard isEnabled else { return }
    var sent = Set(UserDefaults.standard.stringArray(forKey: sentKey) ?? [])
    let center = UNUserNotificationCenter.current()
    for holding in holdings where holding.shares > 0 {
      guard let quote = quotes[holding.symbol] else { continue }
      if let next = quote.projectedDividends.first, next.amount > 0 {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now),
                                                   to: Calendar.current.startOfDay(for: next.date)).day ?? 99
        let id = "exdiv-\(holding.symbol)-\(next.date.formatted(.iso8601.year().month().day()))"
        if (1...3).contains(days), !sent.contains(id),
           let reminder = Calendar.current.date(byAdding: .day, value: -1, to: next.date),
           let at = Calendar.current.date(bySettingHour: 9, minute: 30, second: 0, of: reminder) {
          let content = UNMutableNotificationContent()
          content.title = String(localized: "\(holding.symbol) goes ex-dividend tomorrow")
          let total = quote.formatted(next.amount * holding.shares)
          content.body = next.isDeclared == true
            ? String(localized: "Own it at today's close to get \(quote.formatted(next.amount)) a share, \(total) for your shares. Declared by the company.")
            : String(localized: "Own it at today's close to get about \(quote.formatted(next.amount)) a share, \(total) for your shares. Expected from last year's dates.")
          content.sound = .default
          content.userInfo = ["symbol": holding.symbol]
          let trigger = at > .now
            ? UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: at), repeats: false)
            : nil
          try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
          sent.insert(id)
        }
      }
      // Payday: a declared dividend's payment date is today, so the money arrives in the account today.
      for declared in quote.upcomingDividends ?? [] {
        guard let paid = declared.paymentDate, Calendar.current.isDateInToday(paid), declared.amount > 0 else { continue }
        let id = "payday-\(holding.symbol)-\(paid.formatted(.iso8601.year().month().day()))"
        guard !sent.contains(id) else { continue }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "\(holding.symbol) pays you today")
        content.body = String(localized: "\(quote.formatted(declared.amount * holding.shares)) in dividends for your \(holding.shares.formatted()) shares, before any taxes.")
        content.sound = .default
        content.userInfo = ["symbol": holding.symbol]
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
        sent.insert(id)
      }
      // A raise: the newest payment at least 2% above the one before it, paid in the last ten days. Stocks only: an
      // ETF's payout follows what its holdings paid that quarter, so it moves up and down without anyone raising it.
      let paid = quote.dividends.sorted { $0.date < $1.date }
      if quote.assetType.uppercased() != "ETF", paid.count >= 2, let latest = paid.last, let before = paid.dropLast().last, before.amount > 0,
         latest.amount >= before.amount * 1.02, latest.date > .now.addingTimeInterval(-10 * 86_400) {
        let id = "raise-\(holding.symbol)-\(latest.date.formatted(.iso8601.year().month().day()))"
        if !sent.contains(id) {
          let content = UNMutableNotificationContent()
          let change = (latest.amount / before.amount - 1).formatted(.percent.precision(.fractionLength(1)))
          content.title = String(localized: "\(holding.symbol) raised its dividend \(change)")
          let yearly = quote.formatted(quote.trailingAnnualDividend * holding.shares)
          content.body = String(localized: "Now \(quote.formatted(latest.amount)) a share, up from \(quote.formatted(before.amount)). Your yearly income from it: about \(yearly).")
          content.sound = .default
          content.userInfo = ["symbol": holding.symbol]
          try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
          sent.insert(id)
        }
      }
    }
    // Only the recent ones need remembering.
    UserDefaults.standard.set(Array(sent.suffix(200)), forKey: sentKey)
  }
}
