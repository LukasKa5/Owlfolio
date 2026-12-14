import Foundation

/// The week in one look, for the weekly notification and the Your Week widget: how the portfolio did over the last
/// five sessions against the S&P 500, its best and worst stock, and the plan closest to happening.
struct WeekReport: Hashable {
  struct Mover: Hashable {
    var symbol: String
    var change: Double
  }

  /// The portfolio over the last five sessions.
  var change: Double
  var amount: Double
  var currency: String
  /// The S&P 500 (through SPY) over the same five sessions.
  var market: Double?
  var best: Mover?
  var worst: Mover?
  /// The buy or sell plan closest to happening, and how far it still is.
  var nearest: (symbol: String, distance: Double, isBuy: Bool)?

  static func == (lhs: WeekReport, rhs: WeekReport) -> Bool {
    lhs.change == rhs.change && lhs.best == rhs.best && lhs.worst == rhs.worst && lhs.nearest?.symbol == rhs.nearest?.symbol
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(change)
    hasher.combine(best)
  }

  /// Ahead of the market by this many percentage points, or behind when negative.
  var lead: Double? { market.map { change - $0 } }

  func formatted(_ value: Double) -> String {
    value.formatted(.currency(code: currency).precision(.fractionLength(abs(value) >= 1_000 ? 0 : 2)))
  }

  /// Nil when nothing is owned or there isn't a week of prices yet.
  static func make(stocks: [WatchedStock], quotes: [String: Quote], currency: String, rates: [String: Double],
                   targets: [WatchedTarget], benchmark: Quote?) -> WeekReport? {
    guard let portfolio = WatchPortfolio.make(stocks: stocks, quotes: quotes, currency: currency, rates: rates, sessions: 6),
          portfolio.history.count >= 6, let start = portfolio.history.first, start > 0 else { return nil }
    let movers = stocks.filter(\.isOwned).compactMap { stock -> Mover? in
      guard let quote = quotes[stock.symbol], quote.closes.count > 5 else { return nil }
      return Mover(symbol: stock.symbol, change: quote.change(over: 5))
    }
    .sorted { $0.change > $1.change }
    let nearest = TargetStatus.sorted(targets: targets.filter { $0.rule.kind.isZone || $0.rule.kind == .priceBelow || $0.rule.kind == .priceAbove },
                                      quotes: quotes)
      .first { $0.distance != nil }
      .map { (symbol: $0.target.symbol, distance: $0.distance ?? 0, isBuy: $0.target.rule.kind == .buyZone || $0.target.rule.kind == .priceBelow) }
    return WeekReport(change: portfolio.value / start - 1, amount: portfolio.value - start, currency: currency,
                      market: benchmark.flatMap { $0.closes.count > 5 ? $0.change(over: 5) : nil },
                      best: movers.first, worst: movers.count > 1 ? movers.last : nil, nearest: nearest)
  }

  static func load() -> WeekReport? {
    make(stocks: TargetSnapshotStore.loadStocks(), quotes: TargetSnapshotStore.loadQuotes(),
         currency: TargetSnapshotStore.loadBaseCurrency(), rates: TargetSnapshotStore.loadRates(),
         targets: TargetSnapshotStore.loadTargets(), benchmark: Benchmark.quote)
  }

  /// The notification, in two plain lines.
  var headline: String {
    let percent = change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    guard let lead else { return String(localized: "Your week: \(percent)") }
    let points = abs(lead * 100).formatted(.number.precision(.fractionLength(1)))
    return lead >= 0
      ? String(localized: "Your week: \(percent), \(points) points ahead of the S&P 500")
      : String(localized: "Your week: \(percent), \(points) points behind the S&P 500")
  }

  var details: String {
    var parts: [String] = []
    if let best { parts.append(String(localized: "Best: \(best.symbol) \(best.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))")) }
    if let worst { parts.append(String(localized: "Worst: \(worst.symbol) \(worst.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))")) }
    if let nearest {
      let distance = nearest.distance.formatted(.percent.precision(.fractionLength(1)))
      parts.append(nearest.isBuy ? String(localized: "\(nearest.symbol) is \(distance) from your buy zone") : String(localized: "\(nearest.symbol) is \(distance) from your sell zone"))
    }
    return parts.joined(separator: " · ")
  }
}
