import Foundation

/// One quarter's earnings: what analysts expected per share and, once reported, what the company made.
struct EarningsReport: Codable, Hashable, Identifiable {
  var date: Date
  /// "Before Open" or "After Hours", when known.
  var time: String?
  var estimate: Double?
  var actual: Double?

  var id: Date { date }
  var surprise: Double? {
    guard let estimate, let actual, estimate != 0 else { return nil }
    return (actual - estimate) / abs(estimate)
  }
  var isAfterClose: Bool { time?.localizedCaseInsensitiveContains("after") ?? false }
}

/// A stock's earnings record, and the numbers worked out from it together with its prices and the user's own plan.
struct EarningsHistory: Codable, Hashable {
  var reports: [EarningsReport]

  func next(after now: Date = .now) -> EarningsReport? {
    let today = Calendar.current.startOfDay(for: now)
    return reports.filter { $0.actual == nil && $0.date >= today }.min { $0.date < $1.date }
  }

  /// Reported quarters, newest first.
  var past: [EarningsReport] {
    reports.filter { $0.actual != nil }.sorted { $0.date > $1.date }
  }

  var beats: Int { past.filter { ($0.surprise ?? 0) > 0 }.count }

  var averageSurprise: Double? {
    let values = past.compactMap(\.surprise)
    return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
  }

  /// How the price moved on the session that reacted to each report, newest first, as far as the quote's history goes.
  func moves(quote: Quote) -> [Double] {
    guard quote.dates.count == quote.closes.count else { return [] }
    let calendar = Calendar.current
    return past.compactMap { report in
      let day = calendar.startOfDay(for: report.date)
      guard let index = quote.dates.firstIndex(where: { $0 >= day }) else { return nil }
      let from = report.isAfterClose ? index : index - 1
      guard from >= 0, from + 1 < quote.closes.count, quote.closes[from] > 0 else { return nil }
      return quote.closes[from + 1] / quote.closes[from] - 1
    }
  }

  /// The average size of those moves, up or down.
  func typicalMove(quote: Quote) -> Double? {
    let values = moves(quote: quote)
    return values.isEmpty ? nil : values.map(abs).reduce(0, +) / Double(values.count)
  }

  /// How many past reactions were big enough, in the right direction, to reach the user's alert from today's price.
  func reach(of rule: AlertRule, quote: Quote) -> (hits: Int, total: Int)? {
    let values = moves(quote: quote)
    guard !values.isEmpty, let distance = rule.distance(for: quote) else { return nil }
    let down = rule.kind.side == .buy
    let hits = values.filter { down ? $0 <= -distance : $0 >= distance }.count
    return (hits, values.count)
  }
}

/// What's coming across the whole portfolio: who reports soon, how much of the money that touches, and how much a
/// typical reaction would move it.
struct EarningsOutlook {
  struct Item: Identifiable {
    var symbol: String
    var report: EarningsReport
    var weight: Double
    /// The typical reaction in money, for this position.
    var swing: Double?
    var id: String { symbol }
  }

  var items: [Item]
  var exposure: Double { items.map(\.weight).reduce(0, +) }
  var swing: Double { items.compactMap(\.swing).reduce(0, +) }

  static func make(positions: [(symbol: String, value: Double, weight: Double, quote: Quote)], histories: [String: EarningsHistory],
                   days: Int = 14, now: Date = .now) -> EarningsOutlook {
    let limit = now.addingTimeInterval(Double(days) * 86_400)
    let items = positions.compactMap { position -> Item? in
      guard let history = histories[position.symbol], let next = history.next(after: now), next.date <= limit else { return nil }
      return Item(symbol: position.symbol, report: next, weight: position.weight,
                  swing: history.typicalMove(quote: position.quote).map { $0 * position.value })
    }
    return EarningsOutlook(items: items.sorted { $0.report.date < $1.report.date })
  }
}
