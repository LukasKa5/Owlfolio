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
    /// The ex-dividend date: own the shares at the close the day before.
    var date: Date
    var amount: Double
    /// When the money arrives, once the company has declared it.
    var paymentDate: Date? = nil
    /// Declared by the company, rather than expected from last year.
    var isDeclared = false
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
    // Worked out once too: the money-weighted return solves for a rate over every transaction.
    realizedGain = Self.realizedGain(holdings: holdings, quotes: quotes, convert: convert)
    feesPaid = Self.feesPaid(holdings: holdings, quotes: quotes, convert: convert)
    moneyWeighted = Self.moneyWeighted(holdings: holdings, quotes: quotes, convert: convert)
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

  // MARK: Transactions

  /// What sells have locked in across every stock, sold out ones too, in the base currency at today's rates. Nil when
  /// nothing has been sold.
  let realizedGain: Double?

  private static func realizedGain(holdings: [Holding], quotes: [String: Quote], convert: (Double, String) -> Double?) -> Double? {
    var total = 0.0
    var any = false
    for holding in holdings where !holding.purchases.isEmpty {
      let ledger = holding.ledger
      guard ledger.hasSells, let currency = quotes[holding.symbol]?.currency,
            let gain = convert(ledger.realizedGain, currency) else { continue }
      total += gain
      any = true
    }
    return any ? total : nil
  }

  /// Every fee entered with a transaction, in the base currency.
  let feesPaid: Double

  private static func feesPaid(holdings: [Holding], quotes: [String: Quote], convert: (Double, String) -> Double?) -> Double {
    holdings.reduce(0) { total, holding in
      guard let currency = quotes[holding.symbol]?.currency else { return total }
      return total + (convert(holding.ledger.fees, currency) ?? 0)
    }
  }

  /// The money-weighted return (internal rate of return, what Parqet calls IZF): every buy as money in, every sell as
  /// money out, today's value as the last money out, each on its own date. Unlike the time-weighted return, it counts
  /// when and how much was put in, so it answers "how did my money do", timing included. Per year once the first buy
  /// is a year old, otherwise for the time so far. Only stocks with dated transactions and known prices count.
  let moneyWeighted: (rate: Double, isAnnual: Bool)?

  private static func moneyWeighted(holdings: [Holding], quotes: [String: Quote], convert: (Double, String) -> Double?) -> (rate: Double, isAnnual: Bool)? {
    var flows: [(date: Date, amount: Double)] = []
    for holding in holdings {
      guard let quote = quotes[holding.symbol] else { continue }
      let rate = convert(1, quote.currency) ?? 0
      guard rate > 0 else { continue }
      let transactions = holding.purchases
      if !transactions.isEmpty {
        guard !transactions.contains(where: { !$0.isSell && $0.price <= 0 }) else { continue }
        for transaction in transactions {
          let gross = transaction.shares * transaction.price
          flows.append((transaction.date, (transaction.isSell ? gross - transaction.fee : -(gross + transaction.fee)) * rate))
        }
      } else {
        // Without dated transactions there's no telling when the money went in, so it can't be weighed fairly.
        continue
      }
      if holding.isOwned { flows.append((.now, holding.shares * quote.price * rate)) }
    }
    guard let first = flows.map(\.date).min(), flows.contains(where: { $0.amount < 0 }), flows.contains(where: { $0.amount > 0 }) else { return nil }
    let years = Date.now.timeIntervalSince(first) / (365.25 * 86_400)
    guard years > 7 / 365.25 else { return nil }
    let timed = flows.map { (max(0, $0.date.timeIntervalSince(first)) / (365.25 * 86_400), $0.amount) }
    func value(_ rate: Double) -> Double { timed.reduce(0) { $0 + $1.1 / pow(1 + rate, $1.0) } }
    // The rate where everything put in and taken out balances: found by halving, which always settles.
    var low = -0.9999, high = 10.0
    guard value(low) * value(high) < 0 else { return nil }
    for _ in 0..<200 {
      let middle = (low + high) / 2
      if value(low) * value(middle) <= 0 { high = middle } else { low = middle }
    }
    let annual = (low + high) / 2
    return years >= 1 ? (annual, true) : (pow(1 + annual, years) - 1, false)
  }

  /// Combined value over the last `sessions` trading days, using today's exchange rates. Each day counts the shares
  /// held that day: a position with dated purchases only adds what was bought by then, so buying yesterday never
  /// shows as if it had been held for years. Positions without dates count as held throughout.
  func history(sessions: Int) -> (values: [Double], dates: [Date]) {
    guard let aligned = alignedSeries(sessions: sessions) else { return ([], []) }
    let values = aligned.dates.indices.map { index in
      aligned.series.reduce(0) { total, item in
        total + item.shares[index] * item.rate * item.prices[index]
      }
    }
    return (values, aligned.dates)
  }

  /// The portfolio's performance over the last `sessions` trading days as an index, time-weighted: each day's move is
  /// what the shares held the day before did, so money added on a buy is never counted as a gain. Days before
  /// anything was held are 0, so comparisons start on the first day the portfolio existed. Scaled to end at today's
  /// value, so a window's first and last values give its return.
  func performance(sessions: Int) -> (values: [Double], dates: [Date]) {
    guard let aligned = alignedSeries(sessions: sessions), aligned.dates.count > 1 else { return ([], []) }
    var index: [Double] = []
    var level = 0.0
    for day in aligned.dates.indices {
      if day == 0 {
        let held = aligned.series.reduce(0) { $0 + $1.shares[0] * $1.rate * $1.prices[0] }
        level = held > 0 ? 1 : 0
        index.append(level)
        continue
      }
      var before = 0.0, after = 0.0
      for item in aligned.series {
        let shares = item.shares[day - 1]
        before += shares * item.rate * item.prices[day - 1]
        after += shares * item.rate * item.prices[day]
      }
      if before > 0 {
        level = level == 0 ? 1 : level * (after / before)
      } else {
        // Nothing held yet: the index starts on the first day something is.
        let held = aligned.series.reduce(0) { $0 + $1.shares[day] * $1.rate * $1.prices[day] }
        if held > 0 && level == 0 { level = 1 }
      }
      index.append(level)
    }
    let scale = (index.last ?? 0) > 0 ? totalValue / index.last! : 0
    return (index.map { $0 * scale }, aligned.dates)
  }

  /// Every position's closes over the same last trading days, newest last. A position without history yet (a fund
  /// that just loaded, a new listing) is left out rather than wiping the whole line.
  private func alignedSeries(sessions: Int) -> (series: [(shares: [Double], rate: Double, prices: [Double], dates: [Date])], dates: [Date])? {
    let series = positions.map { position in
      (holding: position.holding, rate: convert(1, position.quote.currency) ?? 0, recent: position.quote.recent(sessions))
    }
    .filter { $0.recent.values.count > 20 && $0.recent.values.count == $0.recent.dates.count }
    guard let length = series.map(\.recent.values.count).min(), length > 1,
          let reference = series.max(by: { $0.recent.dates.count < $1.recent.dates.count }) else { return nil }
    return (series.map { item in
      let dates = Array(item.recent.dates.suffix(length))
      return (Self.sharesHeld(item.holding, on: dates), item.rate, Array(item.recent.values.suffix(length)), dates)
    }, Array(reference.recent.dates.suffix(length)))
  }

  /// The shares held at the close of each day: with dated purchases, only those bought by that day; without, today's
  /// shares throughout, since nothing says when they were bought.
  private static func sharesHeld(_ holding: Holding, on dates: [Date]) -> [Double] {
    let lots = holding.purchases.sorted { $0.date < $1.date }
    guard !lots.isEmpty else { return Array(repeating: holding.shares, count: dates.count) }
    let calendar = Calendar.current
    var held = 0.0
    var next = 0
    return dates.map { date in
      let end = calendar.startOfDay(for: date).addingTimeInterval(86_400)
      while next < lots.count, lots[next].date < end {
        held += lots[next].isSell ? -lots[next].shares : lots[next].shares
        next += 1
      }
      return max(0, held)
    }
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
          .map { Payment(symbol: position.holding.symbol, date: payment.date, amount: $0,
                         paymentDate: payment.paymentDate, isDeclared: payment.isDeclared ?? false) }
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
  /// Price plans, closest first: zones, price levels and position targets. Signals such as "moves 5% in a day" have
  /// no price to get close to, so they're never listed as almost there.
  var nearestAlerts: [PriceAlert] {
    activeAlerts.filter { [.zones, .position].contains($0.kind.category) }.sorted { lhs, rhs in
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
