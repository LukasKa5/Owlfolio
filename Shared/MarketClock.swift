import Foundation
import os

/// When the US stock market is open, so Dippy can sleep while it's closed.
enum MarketClock {
  static var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
    return calendar
  }

  /// When the market next opens, or closes if it's open now.
  static func nextChange(after date: Date = .now) -> Date {
    let calendar = Self.calendar
    if isOpen(at: date) {
      return calendar.date(bySettingHour: 16, minute: 0, second: 0, of: date) ?? date
    }
    for day in 0..<8 {
      guard let candidateDay = calendar.date(byAdding: .day, value: day, to: date),
            let open = calendar.date(bySettingHour: 9, minute: 30, second: 0, of: candidateDay) else { continue }
      let weekday = calendar.component(.weekday, from: open)
      if (2...6).contains(weekday) && open > date { return open }
    }
    return date.addingTimeInterval(86_400)
  }

  static func isOpen(at date: Date = .now) -> Bool {
    #if DEBUG
    // Screenshot captures run at 9:41 on a trading day, with the market open, whatever the real time.
    if QuoteService.marketingDate != nil, abs(date.timeIntervalSinceNow) < 60 {
      // `-marketClosed` shows the evening instead: Dippy asleep, for the last screenshot.
      return !ProcessInfo.processInfo.arguments.contains("-marketClosed")
    }
    #endif
    let calendar = Self.calendar
    let weekday = calendar.component(.weekday, from: date)
    guard (2...6).contains(weekday) else { return false }
    let minutes = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    return minutes >= 9 * 60 + 30 && minutes < 16 * 60
  }
}

extension MarketClock {
  /// True when the latest session started before today, in New York: a weekend, a holiday, or a morning before the open.
  static func isLastSessionBeforeToday(_ lastSession: Date?, now: Date = .now) -> Bool {
    #if DEBUG
    if QuoteService.marketingDate != nil { return false }
    #endif
    guard let lastSession else { return false }
    // A session started before today exactly when it's earlier than today's midnight, so only "now" needs the
    // calendar, and that answer is kept for the rest of the day. This runs for every quote on every redraw.
    return lastSession < startOfDay(now)
  }

  private static let dayCache = OSAllocatedUnfairLock<(start: Date, end: Date)?>(initialState: nil)

  /// Midnight in New York for `now`, worked out once a day.
  static func startOfDay(_ now: Date) -> Date {
    if let cached = dayCache.withLock({ $0 }), now >= cached.start, now < cached.end { return cached.start }
    let start = calendar.startOfDay(for: now)
    let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
    dayCache.withLock { $0 = (start, end) }
    return start
  }
}

extension MarketClock {
  /// True on a trading day before today's session has its first price: a new day, so today's change is 0%.
  static func isAwaitingSession(lastSession: Date?, now: Date = .now) -> Bool {
    #if DEBUG
    if QuoteService.marketingDate != nil { return false }
    #endif
    guard let lastSession else { return false }
    let calendar = Self.calendar
    guard (2...6).contains(calendar.component(.weekday, from: now)) else { return false }
    return calendar.startOfDay(for: lastSession) < calendar.startOfDay(for: now)
  }
}

extension MarketClock {
  /// Where the US market is in its day, in New York time.
  enum Phase: Equatable {
    /// 4:00 to 9:30 on a weekday.
    case preMarket
    case open
    /// 4:00 to 8:00 in the evening on a weekday.
    case afterHours
    /// Overnight on a weekday.
    case overnight
    case weekend
  }

  static func phase(at date: Date = .now) -> Phase {
    if isOpen(at: date) { return .open }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
    let weekday = calendar.component(.weekday, from: date)
    guard (2...6).contains(weekday) else { return .weekend }
    let minutes = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    if minutes >= 4 * 60 && minutes < 9 * 60 + 30 { return .preMarket }
    if minutes >= 16 * 60 && minutes < 20 * 60 { return .afterHours }
    return .overnight
  }
}

/// Dippy's mood, from the market and the user's day.
enum OwlMood: Equatable {
  case sleeping
  case celebrating
  case reassuring
  case calm

  static func current(dayChange: Double?, isAwake: Bool = false) -> OwlMood {
    if !MarketClock.isOpen() && !isAwake { return .sleeping }
    guard let dayChange else { return .calm }
    if dayChange >= 0.01 { return .celebrating }
    if dayChange <= -0.01 { return .reassuring }
    return .calm
  }

  func message(change: Double?) -> String {
    switch self {
    case .sleeping: String(localized: "Markets are closed. Dippy is resting, but your alerts aren't.")
    case _ where !MarketClock.isOpen(): String(localized: "Markets are closed. Dippy is awake and keeping watch.")
    case .celebrating: String(localized: "A green day. Dippy is watching your zones.")
    case .reassuring: String(localized: "A red day. Dips are where good plans pay off.")
    case .calm: String(localized: "All quiet. Dippy is watching your zones.")
    }
  }
}
