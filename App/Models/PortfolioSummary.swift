import Foundation

/// Portfolio totals, history, allocation, and dividends in the user's base currency.
struct PortfolioSummary {
  struct Position: Identifiable {
    var holding: Holding
    var quote: Quote
    var value: Double
    var cost: Double
    var dayChangeAmount: Double
    var weight: Double = 0
    var annualDividend: Double

    var id: String { holding.symbol }
    var totalReturn: Double? { cost > 0 ? value / cost - 1 : nil }
  }

  struct Slice: Identifiable {
    var label: String
    var value: Double
    var share: Double
    /// A shorter name for a legend that's tight on room, like "US" for United States.
    var shortLabel: String? = nil
    var id: String { label }
  }

  struct Payment: Identifiable {
    var symbol: String
    var date: Date
    var amount: Double
    var id: String { "\(symbol)-\(date.timeIntervalSince1970)" }
  }

  var holdings: [Holding]
  var quotes: [String: Quote]
  var baseCurrency: String
  var convert: (Double, String) -> Double?
  var intraday: [String: IntradaySeries] = [:]

  /// Worked out once, when the summary is made: totals, today and history all read from this, and a screen redraws
  /// many times, so recomputing it on every read made scrolling lag with a bigger portfolio.
  let positions: [Position]

  init(holdings: [Holding], quotes: [String: Quote], baseCurrency: String, convert: @escaping (Double, String) -> Double?,
       intraday: [String: IntradaySeries] = [:]) {
    self.holdings = holdings
    self.quotes = quotes
    self.baseCurrency = baseCurrency
    self.convert = convert
    self.intraday = intraday
    self.positions = Self.makePositions(holdings: holdings, quotes: quotes, convert: convert)
  }

  private static func makePositions(holdings: [Holding], quotes: [String: Quote], convert: (Double, String) -> Double?) -> [Position] {
    let raw = holdings.compactMap { holding -> Position? in
      guard holding.isOwned, let quote = quotes[holding.symbol],
            let value = convert(holding.value(at: quote.price), quote.currency) else { return nil }
      let cost = convert(holding.costBasis, quote.currency) ?? 0
      let previous = convert(holding.shares * quote.referenceClose, quote.currency) ?? value
      let dividend = convert(holding.shares * quote.trailingAnnualDividend, quote.currency) ?? 0
      return Position(holding: holding, quote: quote, value: value, cost: cost, dayChangeAmount: value - previous, annualDividend: dividend)
    }
    let total = raw.reduce(0) { $0 + $1.value }
    return raw.map { position in
      var position = position
      position.weight = total == 0 ? 0 : position.value / total
      return position
    }
    .sorted { $0.value > $1.value }
  }

  var hasPositions: Bool { !positions.isEmpty }

  var totalValue: Double { positions.reduce(0) { $0 + $1.value } }
  var dayChangeAmount: Double { positions.reduce(0) { $0 + $1.dayChangeAmount } }
  var dayChange: Double {
    let previous = totalValue - dayChangeAmount
    return previous == 0 ? 0 : dayChangeAmount / previous
  }

  /// Positions with a known cost basis.
  private var costedPositions: [Position] { positions.filter { $0.cost > 0 } }
  var costBasis: Double { costedPositions.reduce(0) { $0 + $1.cost } }
  var unrealizedGain: Double { costedPositions.reduce(0) { $0 + $1.value - $1.cost } }
  var totalReturn: Double? { costBasis > 0 ? unrealizedGain / costBasis : nil }

  /// Combined value over the last `sessions` trading days, using today's exchange rates.
  func history(sessions: Int) -> (values: [Double], dates: [Date]) {
    // A position without history yet (a fund that just loaded, a new listing) is left out rather than wiping the
    // whole line: one short series used to cut every other stock down to nothing.
    let series = positions.map { position in
      (position.holding.shares * (convert(1, position.quote.currency) ?? 0), position.quote.recent(sessions))
    }
    .filter { $0.1.values.count > 20 && $0.1.values.count == $0.1.dates.count }
    guard let length = series.map(\.1.values.count).min(), length > 1,
          let reference = series.max(by: { $0.1.dates.count < $1.1.dates.count }) else { return ([], []) }
    let values = (0..<length).map { index in
      series.reduce(0) { total, item in total + item.0 * item.1.values[item.1.values.count - length + index] }
    }
    return (values, Array(reference.1.dates.suffix(length)))
  }

  /// Combined value over a preset or custom period (up to the last year).
  func history(period: ChartPeriod) -> (values: [Double], dates: [Date]) {
    if period.isIntraday {
      let series = positions.compactMap { position in
        intraday[position.holding.symbol].map { (position.holding.shares * (convert(1, position.quote.currency) ?? 0), $0) }
      }
      // Stocks with no bars today (a fund, a foreign listing) count at their latest value, so the line still draws.
      let flat = positions.filter { intraday[$0.holding.symbol] == nil }.reduce(0) { $0 + $1.value }
      guard !series.isEmpty, let grid = series.max(by: { $0.1.dates.count < $1.1.dates.count })?.1.dates,
            grid.count > 1 else { return ([], []) }
      // Matched by time, not by position in the list: stocks skip different 5-minute bars, and lining them up by
      // count mixed one stock's morning with another's afternoon, which drew spikes at the start of the day.
      let values = grid.map { date in
        series.reduce(flat) { total, item in
          let (dates, prices) = (item.1.dates, item.1.values)
          let index = dates.lastIndex { $0 <= date } ?? 0
          return total + item.0 * prices[index]
        }
      }
      return (values, grid)
    }
    let full = history(sessions: period == .preset(.fiveYears) ? 1300 : 260)
    return period.slice(values: full.values, dates: full.dates)
  }

  /// The first date with portfolio history.
  var earliestDate: Date { positions.compactMap { $0.quote.dates.first }.min() ?? .now.addingTimeInterval(-365 * 86_400) }

  // MARK: Allocation

  var allocationByHolding: [Slice] {
    positions.map { Slice(label: $0.holding.symbol, value: $0.value, share: $0.weight) }
  }

  var allocationByType: [Slice] { group { $0.quote.assetType.isEmpty ? String(localized: "Other") : Self.typeName($0.quote.assetType) } }

  private func group(by key: (Position) -> String) -> [Slice] {
    let total = totalValue
    return Dictionary(grouping: positions, by: key)
      .map { label, items in
        let value = items.reduce(0) { $0 + $1.value }
        return Slice(label: label, value: value, share: total == 0 ? 0 : value / total)
      }
      .sorted { $0.value > $1.value }
  }

  private static func typeName(_ raw: String) -> String {
    switch raw.uppercased() {
    case "EQUITY": String(localized: "Stocks")
    case "ETF": "ETFs"
    case "CRYPTOCURRENCY": String(localized: "Crypto")
    case "MUTUALFUND": String(localized: "Funds")
    case "INDEX": String(localized: "Indexes")
    default: raw.capitalized
    }
  }

  // MARK: Dividends

  var annualDividendIncome: Double { positions.reduce(0) { $0 + $1.annualDividend } }
  var dividendYield: Double { totalValue == 0 ? 0 : annualDividendIncome / totalValue }
  var yieldOnCost: Double? { costBasis > 0 ? costedPositions.reduce(0) { $0 + $1.annualDividend } / costBasis : nil }

  /// Expected payments over the next twelve months.
  var upcomingPayments: [Payment] {
    positions.flatMap { position in
      position.quote.projectedDividends.compactMap { payment in
        convert(payment.amount * position.holding.shares, position.quote.currency)
          .map { Payment(symbol: position.holding.symbol, date: payment.date, amount: $0) }
      }
    }
    .sorted { $0.date < $1.date }
  }

  /// Expected dividend income for each of the next twelve months.
  var monthlyDividends: [(month: Date, amount: Double)] {
    let calendar = Calendar.current
    let start = calendar.date(from: calendar.dateComponents([.year, .month], from: .now)) ?? .now
    return (0..<12).map { offset in
      let month = calendar.date(byAdding: .month, value: offset, to: start) ?? start
      let amount = upcomingPayments
        .filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
        .reduce(0) { $0 + $1.amount }
      return (month, amount)
    }
  }

  // MARK: Alerts and planning

  var activeAlerts: [PriceAlert] { holdings.flatMap(\.activeAlerts) }

  /// Active alerts sorted closest-to-trigger first.
  var nearestAlerts: [PriceAlert] {
    activeAlerts.sorted { lhs, rhs in
      let left = quotes[lhs.symbol].flatMap { lhs.distance(for: $0) } ?? .infinity
      let right = quotes[rhs.symbol].flatMap { rhs.distance(for: $0) } ?? .infinity
      return left < right
    }
  }

  func closeAlertCount(threshold: Double = 0.035) -> Int {
    activeAlerts.filter { alert in
      quotes[alert.symbol].flatMap { alert.distance(for: $0) }.map { $0 < threshold } ?? false
    }.count
  }

  /// Money set aside across active buy alerts, in the base currency.
  var plannedBuys: Double {
    activeAlerts.filter { $0.kind.side == .buy && $0.budget > 0 }.reduce(0) { total, alert in
      total + (quotes[alert.symbol].flatMap { convert(alert.budget, $0.currency) } ?? alert.budget)
    }
  }

  var biggestPosition: Position? { positions.first }
}
