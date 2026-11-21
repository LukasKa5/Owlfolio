import Foundation

/// The daily brief for days the market doesn't trade (weekends and holidays). Nothing moved today, so instead of the
/// day's movers it looks back over the week, day by day, and ahead to the next session and the dividends due.
struct WeekRecap {
  /// Why the market is shut today.
  enum Reason {
    case weekend
    case holiday
  }

  struct Day: Identifiable {
    var date: Date
    var change: Double
    var id: Date { date }
  }

  struct Mover: Identifiable {
    var symbol: String
    var price: String
    var change: Double
    var id: String { symbol }
  }

  struct UpcomingDividend: Identifiable {
    var symbol: String
    var date: Date
    var amount: String
    var id: String { symbol + date.description }
  }

  var reason: Reason
  /// The portfolio's change over the last five sessions, or the watched stocks' average when nothing is owned.
  var weekChange: Double?
  var weekAmount: Double?
  /// Each of the last five sessions, oldest first.
  var days: [Day]
  var movers: [Mover]
  var nextOpen: Date
  var dividends: [UpcomingDividend]

  static let sessions = 5

  /// Nil on a trading day.
  static func reason(quotes: [Quote], now: Date = .now) -> Reason? {
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-quietBrief") { return .weekend }
    #endif
    switch MarketClock.phase(at: now) {
    case .weekend:
      return .weekend
    case .open, .afterHours:
      // The clock doesn't know holidays, the prices do: well past the open and still no session today.
      let calendar = MarketClock.calendar
      let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
      guard minutes >= 10 * 60 + 15, !quotes.isEmpty, quotes.allSatisfy(\.isShowingLastSession) else { return nil }
      return .holiday
    default:
      return nil
    }
  }

  static func make(reason: Reason, holdings: [Holding], quotes: [String: Quote], toBase: (Double, String) -> Double?,
                   now: Date = .now) -> WeekRecap {
    let pairs = holdings.compactMap { holding in quotes[holding.symbol].map { (holding, $0) } }
      .filter { $0.1.closes.count > sessions }
    let owned = pairs.filter { $0.0.isOwned }

    /// What the portfolio was worth `offset` sessions ago, in the base currency. A watchlist counts every stock the
    /// same, each as 1 at the start of the week.
    func value(at offset: Int) -> Double {
      if owned.isEmpty {
        return pairs.reduce(0) { total, pair in
          let closes = pair.1.closes
          let start = closes[closes.count - 1 - sessions]
          return start > 0 ? total + closes[closes.count - 1 - offset] / start : total
        }
      }
      return owned.reduce(0) { total, pair in
        let (holding, quote) = pair
        let amount = holding.shares * quote.closes[quote.closes.count - 1 - offset]
        return total + (toBase(amount, quote.currency) ?? amount)
      }
    }

    var days: [Day] = []
    var weekChange: Double?
    var weekAmount: Double?
    if let reference = pairs.first?.1 {
      let start = value(at: sessions)
      let end = value(at: 0)
      if start > 0 {
        weekChange = end / start - 1
        if !owned.isEmpty { weekAmount = end - start }
      }
      for offset in stride(from: sessions - 1, through: 0, by: -1) {
        let before = value(at: offset + 1)
        guard before > 0, reference.dates.count > offset else { continue }
        days.append(Day(date: reference.dates[reference.dates.count - 1 - offset], change: value(at: offset) / before - 1))
      }
    }

    let movers = pairs.map { holding, quote in
      let start = quote.closes[quote.closes.count - 1 - sessions]
      return Mover(symbol: holding.symbol, price: quote.formatted(quote.price), change: start > 0 ? quote.price / start - 1 : 0)
    }
    .sorted { abs($0.change) > abs($1.change) }

    let nextWeek = now.addingTimeInterval(8 * 86_400)
    let dividends = owned.flatMap { holding, quote in
      quote.projectedDividends
        .filter { $0.date > now && $0.date < nextWeek }
        .map { UpcomingDividend(symbol: holding.symbol, date: $0.date, amount: quote.formatted($0.amount * holding.shares)) }
    }
    .sorted { $0.date < $1.date }

    return WeekRecap(reason: reason, weekChange: weekChange, weekAmount: weekAmount, days: days,
                     movers: Array(movers.prefix(5)), nextOpen: MarketClock.nextChange(after: now), dividends: dividends)
  }

  /// What Dippy says first.
  var greeting: String {
    switch reason {
    case .weekend:
      String(localized: "Happy \(Date.now.formatted(.dateTime.weekday(.wide)))! The market is closed, so here's your week.")
    case .holiday:
      String(localized: "The market is closed today for a holiday. Here's how your week went.")
    }
  }

  /// The best and the worst day of the week, for one plain sentence under the days.
  var weekLine: String? {
    guard let best = days.max(by: { $0.change < $1.change }), let worst = days.min(by: { $0.change < $1.change }),
          best.id != worst.id else { return nil }
    let bestDay = best.date.formatted(.dateTime.weekday(.wide))
    let worstDay = worst.date.formatted(.dateTime.weekday(.wide))
    return String(localized: "Best day: \(bestDay). Toughest: \(worstDay).")
  }
}
