import Foundation

/// Today's portfolio against a benchmark over the past year, from daily closes only: returns over each period, what
/// €10,000 would have become, month by month, how it behaves when the market falls or rises, risk side by side, and
/// which positions made the difference. Pure, so every number can be tested and trusted.
struct MarketMatchup {
  enum Span: String, CaseIterable, Identifiable {
    case month, threeMonths, sixMonths, ytd, year
    var id: Self { self }

    var title: String {
      switch self {
      case .month: String(localized: "1M")
      case .threeMonths: String(localized: "3M")
      case .sixMonths: String(localized: "6M")
      case .ytd: String(localized: "YTD")
      case .year: String(localized: "1Y")
      }
    }

    var longTitle: String {
      switch self {
      case .month: String(localized: "1 month")
      case .threeMonths: String(localized: "3 months")
      case .sixMonths: String(localized: "6 months")
      case .ytd: String(localized: "This year")
      case .year: String(localized: "12 months")
      }
    }
  }

  struct Point: Identifiable {
    var date: Date
    var you: Double
    var market: Double
    var id: Date { date }
  }

  struct Month: Identifiable {
    var start: Date
    var you: Double
    var market: Double
    var id: Date { start }
    var difference: Double { you - market }
  }

  struct Contribution: Identifiable {
    var symbol: String
    var stockReturn: Double
    /// Percentage points this position added to (or took from) the lead over the benchmark.
    var points: Double
    var id: String { symbol }
  }

  struct Risk {
    var volatility: Double
    var maxDrawdown: Double
    var worstDay: Double
    var bestDay: Double
  }

  /// Both lines on the same trading days: your value and the benchmark's close.
  let dates: [Date]
  let you: [Double]
  let market: [Double]
  /// Which benchmark this was worked out against, so a changed choice reloads.
  var benchmarkSymbol: String?
  /// Each position's share and its own closes on the same days.
  let positions: [(symbol: String, weight: Double, closes: [Double])]

  init?(portfolio: (values: [Double], dates: [Date]), benchmark: Quote, positions: [PortfolioSummary.Position]) {
    guard portfolio.values.count == portfolio.dates.count, benchmark.closes.count == benchmark.dates.count,
          !benchmark.closes.isEmpty else { return nil }
    var dates: [Date] = []
    let benchmarkDays = benchmark.dates.map { Self.day($0) }
    var you: [Double] = []
    var market: [Double] = []
    var cursor = 0
    for (date, value) in zip(portfolio.dates, portfolio.values) where value > 0 {
      let day = Self.day(date)
      while cursor + 1 < benchmarkDays.count, benchmarkDays[cursor + 1] <= day { cursor += 1 }
      guard benchmarkDays[cursor] <= day, benchmark.closes[cursor] > 0 else { continue }
      dates.append(date)
      you.append(value)
      market.append(benchmark.closes[cursor])
    }
    guard dates.count > 15 else { return nil }
    self.dates = dates
    self.you = you
    self.market = market
    // One forward pass per position, comparing whole days by number: searching every date for every day, with a
    // calendar call each time, took long enough to stutter Home whenever prices refreshed.
    let days = dates.map { Self.day($0) }
    self.positions = positions.map { position in
      let quote = position.quote
      let quoteDays = quote.dates.map { Self.day($0) }
      var index = -1
      let closes = days.map { day -> Double in
        while index + 1 < quoteDays.count, quoteDays[index + 1] <= day { index += 1 }
        return index >= 0 && quote.closes.indices.contains(index) ? quote.closes[index] : 0
      }
      return (position.holding.symbol, position.weight, closes)
    }
  }

  /// A date as a whole day number in the user's time zone, cheap to compare.
  private static func day(_ date: Date) -> Int {
    Int((date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: date))) / 86_400)
  }

  // MARK: Periods

  /// Index of the first session in the span.
  func startIndex(_ span: Span) -> Int {
    let sessions: Int? = switch span {
    case .month: 21
    case .threeMonths: 63
    case .sixMonths: 126
    case .year: 252
    case .ytd: nil
    }
    if span == .ytd {
      let year = Calendar.current.component(.year, from: dates.last ?? .now)
      return dates.firstIndex { Calendar.current.component(.year, from: $0) == year }.map { max(0, $0 - 1) } ?? 0
    }
    guard let sessions else { return 0 }
    return max(0, dates.count - 1 - sessions)
  }

  func isAvailable(_ span: Span) -> Bool {
    switch span {
    case .month: dates.count > 15
    case .threeMonths: dates.count > 63
    case .sixMonths: dates.count > 126
    case .ytd, .year: true
    }
  }

  func returns(_ span: Span) -> (you: Double, market: Double) {
    let start = startIndex(span)
    guard let lastYou = you.last, let lastMarket = market.last, you[start] > 0, market[start] > 0 else { return (0, 0) }
    return (lastYou / you[start] - 1, lastMarket / market[start] - 1)
  }

  /// Both lines from the start of the span, as the change since then.
  func points(_ span: Span) -> [Point] {
    let start = startIndex(span)
    return (start..<dates.count).map { index in
      Point(date: dates[index], you: you[index] / you[start] - 1, market: market[index] / market[start] - 1)
    }
  }

  // MARK: Any chart period

  /// The sessions a chart period covers: the last n for a preset, everything for 5Y, the chosen days for a custom range.
  func window(_ period: ChartPeriod) -> ClosedRange<Int> {
    let last = dates.count - 1
    switch period {
    case .preset(let range):
      guard let sessions = range.sessions else { return 0...last }
      return max(0, last - sessions)...last
    case .custom(let span):
      let from = Calendar.current.startOfDay(for: span.lowerBound)
      let to = Calendar.current.startOfDay(for: span.upperBound).addingTimeInterval(86_400)
      let start = dates.firstIndex { $0 >= from } ?? 0
      let end = dates.lastIndex { $0 < to } ?? last
      return start < end ? start...end : max(0, end - 1)...max(end, 1)
    }
  }

  func returns(in window: ClosedRange<Int>) -> (you: Double, market: Double) {
    let a = window.lowerBound, b = window.upperBound
    guard you.indices.contains(b), you[a] > 0, market[a] > 0 else { return (0, 0) }
    return (you[b] / you[a] - 1, market[b] / market[a] - 1)
  }

  func points(in window: ClosedRange<Int>) -> [Point] {
    let a = window.lowerBound
    return window.map { Point(date: dates[$0], you: you[$0] / you[a] - 1, market: market[$0] / market[a] - 1) }
  }

  func contributions(in window: ClosedRange<Int>) -> [Contribution] {
    let a = window.lowerBound, b = window.upperBound
    let market = returns(in: window).market
    return positions.compactMap { position in
      guard position.closes.indices.contains(b), position.closes[a] > 0, position.closes[b] > 0 else { return nil }
      let stockReturn = position.closes[b] / position.closes[a] - 1
      return Contribution(symbol: position.symbol, stockReturn: stockReturn, points: position.weight * (stockReturn - market))
    }
    .sorted { $0.points > $1.points }
  }

  func growth(of amount: Double, in window: ClosedRange<Int>) -> (you: Double, market: Double) {
    let result = returns(in: window)
    return (amount * (1 + result.you), amount * (1 + result.market))
  }

  // MARK: Months

  /// The last twelve calendar months, each from its last close to the next month's last close.
  var months: [Month] { Array(months(in: dates.indices.lowerBound...max(dates.indices.lowerBound, dates.count - 1)).suffix(12)) }

  /// Every calendar month in the window, each from its last close to the next month's last close.
  func months(in window: ClosedRange<Int>) -> [Month] {
    let calendar = Calendar.current
    var ends: [(start: Date, index: Int)] = []
    for index in window where dates.indices.contains(index) {
      let month = calendar.dateInterval(of: .month, for: dates[index])?.start ?? dates[index]
      if let last = ends.last, last.start == month { ends[ends.count - 1].index = index } else { ends.append((month, index)) }
    }
    guard ends.count > 1 else { return [] }
    return (1..<ends.count).compactMap { position in
      let from = ends[position - 1].index
      let to = ends[position].index
      guard you[from] > 0, market[from] > 0 else { return nil }
      return Month(start: ends[position].start, you: you[to] / you[from] - 1, market: market[to] / market[from] - 1)
    }
  }

  // MARK: Down and up markets

  /// On days the benchmark fell, how much you fell for each 1% it fell; the same for rising days. Below 100% on falling
  /// days and above 100% on rising ones is the combination everyone wants.
  var capture: (down: Double, up: Double)? { capture(in: 0...max(0, dates.count - 1)) }

  /// The same, over the window only.
  func capture(in window: ClosedRange<Int>) -> (down: Double, up: Double)? {
    var downYou = 0.0, downMarket = 0.0, upYou = 0.0, upMarket = 0.0
    let first = max(1, window.lowerBound + 1)
    let last = min(dates.count - 1, window.upperBound)
    guard first <= last else { return nil }
    for index in first...last where you[index - 1] > 0 && market[index - 1] > 0 {
      let mine = you[index] / you[index - 1] - 1
      let theirs = market[index] / market[index - 1] - 1
      if theirs < 0 { downYou += mine; downMarket += theirs } else if theirs > 0 { upYou += mine; upMarket += theirs }
    }
    guard downMarket < 0, upMarket > 0 else { return nil }
    return (downYou / downMarket, upYou / upMarket)
  }

  // MARK: Risk

  var yourRisk: Risk { Self.risk(you) }
  var marketRisk: Risk { Self.risk(market) }

  /// Both risks over the window only, when it has enough days to mean something.
  func risks(in window: ClosedRange<Int>) -> (you: Risk, market: Risk)? {
    let lower = max(0, window.lowerBound), upper = min(dates.count - 1, window.upperBound)
    guard upper - lower >= 5 else { return nil }
    return (Self.risk(Array(you[lower...upper])), Self.risk(Array(market[lower...upper])))
  }

  private static func risk(_ values: [Double]) -> Risk {
    let returns = zip(values.dropFirst(), values).compactMap { $1 > 0 ? $0 / $1 - 1 : nil }
    let mean = returns.reduce(0, +) / Double(max(returns.count, 1))
    let variance = returns.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(max(returns.count - 1, 1))
    var peak = values.first ?? 0
    var drawdown = 0.0
    for value in values {
      peak = max(peak, value)
      if peak > 0 { drawdown = min(drawdown, value / peak - 1) }
    }
    return Risk(volatility: variance.squareRoot() * 252.0.squareRoot(), maxDrawdown: drawdown,
                worstDay: returns.min() ?? 0, bestDay: returns.max() ?? 0)
  }

  // MARK: What made the difference

  /// Each position's part in the gap to the benchmark over the span: its weight times how much better or worse it did.
  func contributions(_ span: Span) -> [Contribution] {
    let start = startIndex(span)
    let market = returns(span).market
    return positions.compactMap { position in
      guard position.closes.indices.contains(start), position.closes[start] > 0, let last = position.closes.last, last > 0 else { return nil }
      let stockReturn = last / position.closes[start] - 1
      return Contribution(symbol: position.symbol, stockReturn: stockReturn, points: position.weight * (stockReturn - market))
    }
    .sorted { $0.points > $1.points }
  }

  /// What a sum put in at the start of the span would be worth now, in yours and in the benchmark.
  func growth(of amount: Double, _ span: Span) -> (you: Double, market: Double) {
    let result = returns(span)
    return (amount * (1 + result.you), amount * (1 + result.market))
  }
}
