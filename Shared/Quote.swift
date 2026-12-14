import Foundation

struct DividendPayment: Codable, Hashable {
  /// The ex-dividend date: own the stock at the close the day before to get this payment.
  var date: Date
  var amount: Double
  /// When the money arrives, for a dividend the company has declared.
  var paymentDate: Date? = nil
  /// Declared by the company, with its real dates, rather than expected from last year's.
  var isDeclared: Bool? = nil
}

/// A dividend the company has declared, with its real dates, from the quote server (Marketstack's dividends).
struct DeclaredDividend: Codable, Hashable {
  var exDate: Date
  var recordDate: Date?
  var paymentDate: Date?
  var amount: Double
  var frequency: String?
}

/// A stock split: `ratio` new shares for every old one (10 for a 10-for-1 split, 0.1 for a 1-for-10 reverse split).
struct StockSplit: Codable, Hashable {
  var date: Date
  var ratio: Double
}

struct Quote: Codable, Hashable {
  var symbol: String
  var name: String
  var currency: String
  var exchange: String = ""
  var assetType: String = ""
  var price: Double
  var previousClose: Double
  /// Daily closes for about a year, oldest first. The last value is the current price.
  var closes: [Double]
  /// Session dates matching `closes`.
  var dates: [Date] = []
  var dividends: [DividendPayment] = []
  /// Splits in the period. Optional, so quotes saved before splits were tracked still decode.
  var splits: [StockSplit]? = nil
  var opens: [Double] = []
  var volumes: [Double] = []
  var updatedAt: Date
  /// How late this price is, when it isn't real-time.
  var delay: TimeInterval?
  /// The quote server couldn't refresh this price while its market is open, so it's older than usual.
  var stale: Bool? = nil
  /// Dividends the company has declared, with ex-date and payment date. Optional, so older quotes still decode.
  var upcomingDividends: [DeclaredDividend]? = nil

  /// Today's change. On a new trading day it's 0% until the session's first price arrives, never yesterday's move.
  /// The close today's change is measured from. While the market is shut today (weekends, holidays, mornings before
  /// the open) that's the close before the last session, so people still see how the last session went.
  var referenceClose: Double {
    if isShowingLastSession, closes.count >= 2, closes[closes.count - 2] > 0 { return closes[closes.count - 2] }
    return previousClose
  }

  var change: Double {
    guard referenceClose != 0 else { return 0 }
    return price / referenceClose - 1
  }

  /// The latest session isn't today's, so the change shown is that session's.
  var isShowingLastSession: Bool { MarketClock.isLastSessionBeforeToday(dates.last) }

  /// "today" during a session, otherwise the last session's weekday, like "Friday".
  var sessionCaption: String {
    guard isShowingLastSession, let last = dates.last else { return String(localized: "today") }
    return last.formatted(.dateTime.weekday(.wide))
  }

  /// Today is a trading day and its session hasn't started yet.
  var isAwaitingSession: Bool { MarketClock.isAwaitingSession(lastSession: dates.last) }

  var high52: Double { closes.max() ?? price }
  var low52: Double { closes.min() ?? price }
  var drawdownFromHigh: Double { high52 == 0 ? 0 : price / high52 - 1 }

  func movingAverage(days: Int) -> Double? {
    guard closes.count >= days, days > 0 else { return nil }
    return closes.suffix(days).reduce(0, +) / Double(days)
  }

  /// The most recent `sessions` closes with their dates.
  func recent(_ sessions: Int) -> (values: [Double], dates: [Date]) {
    (Array(closes.suffix(sessions)), Array(dates.suffix(sessions)))
  }

  /// Dividends paid over the last twelve months, per share.
  var trailingAnnualDividend: Double {
    let cutoff = Date.now.addingTimeInterval(-365 * 24 * 3600)
    return dividends.filter { $0.date > cutoff }.reduce(0) { $0 + $1.amount }
  }

  var dividendYield: Double {
    price == 0 ? 0 : trailingAnnualDividend / price
  }

  /// Expected payment dates for the next twelve months, projected from the last year's schedule.
  var projectedDividends: [DividendPayment] {
    let cutoff = Date.now.addingTimeInterval(-365 * 24 * 3600)
    let lastYear = dividends.filter { $0.date > cutoff }.sorted { $0.date < $1.date }
    let estimated = lastYear.map { payment in
      var date = payment.date
      while date < .now { date = Calendar.current.date(byAdding: .year, value: 1, to: date) ?? date.addingTimeInterval(365 * 24 * 3600) }
      return DividendPayment(date: date, amount: payment.amount)
    }
    // Declared dividends still to come replace the estimate for the same payment (within about a month of it), so
    // the next one shows its real ex-date, payment date and amount.
    let today = Calendar.current.startOfDay(for: .now)
    let declared = (upcomingDividends ?? []).filter { $0.exDate >= today }.map {
      DividendPayment(date: $0.exDate, amount: $0.amount, paymentDate: $0.paymentDate, isDeclared: true)
    }
    let kept = estimated.filter { guess in !declared.contains { abs($0.date.timeIntervalSince(guess.date)) < 32 * 86_400 } }
    return (declared + kept).sorted { $0.date < $1.date }
  }

  // MARK: Indicators

  /// Highest and lowest close before today.
  var previousHigh: Double { closes.dropLast().max() ?? price }
  var previousLow: Double { closes.dropLast().min() ?? price }

  /// Price change over the last `sessions` trading days.
  func change(over sessions: Int) -> Double {
    guard closes.count > sessions, let then = closes.dropLast(sessions).last, then > 0 else { return 0 }
    return price / then - 1
  }

  /// How far today's open gapped from yesterday's close.
  var gap: Double {
    guard let open = opens.last, previousClose > 0, open > 0 else { return 0 }
    return open / previousClose - 1
  }

  /// Today's volume compared with the 20-day average.
  var volumeRatio: Double? {
    guard volumes.count > 21, let today = volumes.last, today > 0 else { return nil }
    let average = volumes.dropLast().suffix(20).reduce(0, +) / 20
    return average > 0 ? today / average : nil
  }

  /// Relative Strength Index with Wilder's smoothing.
  func rsi(period: Int = 14) -> Double? {
    guard closes.count > period + 1 else { return nil }
    let changes = zip(closes.dropFirst(), closes).map { $0 - $1 }
    var gain = changes.prefix(period).map { max($0, 0) }.reduce(0, +) / Double(period)
    var loss = changes.prefix(period).map { max(-$0, 0) }.reduce(0, +) / Double(period)
    for change in changes.dropFirst(period) {
      gain = (gain * Double(period - 1) + max(change, 0)) / Double(period)
      loss = (loss * Double(period - 1) + max(-change, 0)) / Double(period)
    }
    guard loss > 0 else { return 100 }
    return 100 - 100 / (1 + gain / loss)
  }

  private static func ema(_ values: [Double], period: Int) -> [Double] {
    guard let first = values.first else { return [] }
    let k = 2 / Double(period + 1)
    var result = [first]
    for value in values.dropFirst() { result.append(value * k + (result.last ?? value) * (1 - k)) }
    return result
  }

  /// MACD line and its signal line (12, 26, 9).
  var macd: (line: Double, signal: Double)? {
    guard closes.count > 35 else { return nil }
    let fast = Self.ema(closes, period: 12)
    let slow = Self.ema(closes, period: 26)
    let line = zip(fast, slow).map { $0 - $1 }
    let signal = Self.ema(line, period: 9)
    guard let lastLine = line.last, let lastSignal = signal.last else { return nil }
    return (lastLine, lastSignal)
  }

  /// How many sessions in a row the stock has closed lower.
  var losingStreak: Int {
    var count = 0
    var index = closes.count - 1
    while index > 0, closes[index] < closes[index - 1] {
      count += 1
      index -= 1
    }
    return count
  }

  /// This stock's move minus the market's over the same `sessions`.
  func relativeToMarket(over sessions: Int) -> Double? {
    guard let market = Benchmark.quote, market.closes.count > sessions else { return nil }
    return change(over: sessions) - market.change(over: sessions)
  }

  /// Bollinger Bands (20-day average ± 2 standard deviations).
  var bollinger: (lower: Double, middle: Double, upper: Double)? {
    guard closes.count >= 20 else { return nil }
    let window = closes.suffix(20)
    let mean = window.reduce(0, +) / 20
    let deviation = sqrt(window.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / 20)
    return (mean - 2 * deviation, mean, mean + 2 * deviation)
  }

  /// Days until the next expected dividend.
  var daysToNextDividend: Int? {
    projectedDividends.first.map { Calendar.current.dateComponents([.day], from: .now, to: $0.date).day ?? 0 }
  }

  /// A price or amount of this stock, shown in the user's own currency: everything in Owlfolio reads in the currency
  /// they chose, converted at today's rate. Falls back to the stock's own currency until a rate is known.
  func formatted(_ value: Double) -> String {
    if let (amount, code) = Self.displayConversion.convert(value, from: currency) {
      return amount.formatted(.currency(code: code).precision(.fractionLength(amount < 10 ? 2...4 : 2...2)))
    }
    return nativeFormatted(value)
  }

  /// In the currency the stock trades in, for where a price is typed and must match the exchange's.
  func nativeFormatted(_ value: Double) -> String {
    value.formatted(.currency(code: currency).precision(.fractionLength(value < 10 ? 2...4 : 2...2)))
  }

  /// The user's currency and today's rates, set by the app (and read from the shared store by widgets and the watch).
  static let displayConversion = DisplayConversion()
}

/// Converts amounts into the user's chosen currency for display. Thread-safe, read from any view.
final class DisplayConversion: @unchecked Sendable {
  private let lock = NSLock()
  private var base: String?
  private var rates: [String: Double] = [:]

  func update(base: String, rates: [String: Double]) {
    lock.lock(); defer { lock.unlock() }
    self.base = base
    self.rates = rates
  }

  /// Uses the base currency and rates the iPhone app saved, for widgets and the watch.
  func loadShared() {
    update(base: TargetSnapshotStore.loadBaseCurrency(), rates: TargetSnapshotStore.loadRates())
  }

  func convert(_ amount: Double, from currency: String) -> (Double, String)? {
    lock.lock(); defer { lock.unlock() }
    guard let base, currency != base, let rate = rates[currency] else { return nil }
    return (amount * rate, base)
  }
}

enum ChartRange: String, CaseIterable, Identifiable, Codable {
  case day = "1d"
  case week = "5d"
  case month = "1mo"
  case threeMonths = "3mo"
  case year = "1y"
  case fiveYears = "5y"

  var id: Self { self }

  var title: String {
    switch self {
    case .day: "1D"
    case .week: "1W"
    case .month: "1M"
    case .threeMonths: "3M"
    case .year: "1Y"
    case .fiveYears: "5Y"
    }
  }

  /// Sessions covered by this range within a one-year quote, or nil when it needs its own request.
  var sessions: Int? {
    switch self {
    case .day: nil
    case .week: 5
    case .month: 22
    case .threeMonths: 64
    case .year: 260
    case .fiveYears: nil
    }
  }
}
