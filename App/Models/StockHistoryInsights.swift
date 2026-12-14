import Foundation

/// What a stock's own past says, worked out on the device from years of closes: how long it took to climb back after
/// its big falls, how it did in the same month of every year, its best and toughest months and weeks. Numbers no
/// broker shows, recalculated whenever new prices arrive.
struct StockHistoryInsights {
  /// One fall from a high and the climb back to it.
  struct Recovery: Identifiable {
    var start: Date
    var end: Date
    /// The deepest point of the fall, negative.
    var deepest: Double
    var id: Date { start }

    var days: Int { max(1, Calendar.current.dateComponents([.day], from: start, to: end).day ?? 1) }
  }

  /// The same calendar month in one year.
  struct MonthResult: Identifiable {
    var year: Int
    var change: Double
    var id: Int { year }
    /// The middle of that month, for charts.
    var date: Date
  }

  /// The size of fall the recoveries are about: the deepest of 20%, 15% and 10% that happened at least twice.
  var dipSize: Double
  /// Finished recoveries, oldest first, at most six.
  var recoveries: [Recovery]
  /// A fall of that size it's in right now: since when, how deep at worst, and how far below its high today.
  var current: (start: Date, deepest: Double, belowHigh: Double, days: Int)?
  /// The month the seasonality is about: the current one.
  var month: Int
  /// That month in each past year with data, oldest first.
  var monthResults: [MonthResult] { results(for: month) }
  /// Every calendar month in each past year, 1…12, oldest first.
  var monthsByYear: [Int: [MonthResult]]
  /// Every calendar month's average move across the years, 1…12.
  var monthAverages: [Int: Double]
  var bestWeek: (change: Double, date: Date)?
  var worstWeek: (change: Double, date: Date)?
  var years: Double

  init?(closes: [Double], dates: [Date], now: Date = .now) {
    guard closes.count == dates.count, closes.count > 30, let first = dates.first, let last = dates.last else { return nil }
    years = last.timeIntervalSince(first) / (365.25 * 86_400)
    let calendar = Calendar.current

    // Recoveries: the deepest size with enough history to say something.
    var chosen: (Double, [Recovery], (Date, Double, Double)?)?
    for size in [0.20, 0.15, 0.10] {
      let (done, open) = Self.recoveries(closes: closes, dates: dates, size: size)
      if done.count >= 2 { chosen = (size, done, open); break }
      if chosen == nil && !done.isEmpty { chosen = (size, done, open) }
    }
    dipSize = chosen?.0 ?? 0.10
    recoveries = Array((chosen?.1 ?? []).suffix(6))
    current = chosen?.2.map { open in
      (open.0, open.1, open.2, max(1, calendar.dateComponents([.day], from: open.0, to: last).day ?? 1))
    }

    // Each month's last close, to measure months from one month end to the next.
    var lastClose: [Int: Double] = [:] // year * 100 + month
    for (date, close) in zip(dates, closes) {
      let parts = calendar.dateComponents([.year, .month], from: date)
      lastClose[parts.year! * 100 + parts.month!] = close
    }
    func change(year: Int, month: Int) -> Double? {
      let previous = month == 1 ? (year - 1) * 100 + 12 : year * 100 + month - 1
      guard let end = lastClose[year * 100 + month], let start = lastClose[previous], start > 0 else { return nil }
      return end / start - 1
    }

    // Seasonality: every month in every past year; the current month is shown first.
    month = calendar.component(.month, from: now)
    let thisYear = calendar.component(.year, from: now)
    var byMonth: [Int: [MonthResult]] = [:]
    for m in 1...12 {
      for year in (thisYear - 10)...thisYear {
        // This year's months only once they're over.
        if year == thisYear && m >= month { continue }
        guard let move = change(year: year, month: m),
              let date = calendar.date(from: DateComponents(year: year, month: m, day: 15)) else { continue }
        byMonth[m, default: []].append(MonthResult(year: year, change: move, date: date))
      }
    }
    monthsByYear = byMonth

    // Every month's average, for the best and toughest month, from complete months only.
    var averages: [Int: Double] = [:]
    for m in 1...12 {
      let moves = ((thisYear - 10)...thisYear).compactMap { year -> Double? in
        year == thisYear && m >= calendar.component(.month, from: now) ? nil : change(year: year, month: m)
      }
      if moves.count >= 3 { averages[m] = moves.reduce(0, +) / Double(moves.count) }
    }
    monthAverages = averages

    // The best and toughest single week (the closes are weekly).
    var best: (Double, Date)?
    var worst: (Double, Date)?
    for index in 1..<closes.count where closes[index - 1] > 0 {
      let move = closes[index] / closes[index - 1] - 1
      if best == nil || move > best!.0 { best = (move, dates[index]) }
      if worst == nil || move < worst!.0 { worst = (move, dates[index]) }
    }
    bestWeek = best.map { (change: $0.0, date: $0.1) }
    worstWeek = worst.map { (change: $0.0, date: $0.1) }

    if recoveries.isEmpty && monthResults.count < 3 && current == nil { return nil }
  }

  /// One month in each past year, oldest first.
  func results(for month: Int) -> [MonthResult] { monthsByYear[month] ?? [] }

  /// Every time the stock closed `size` below its running high, and when it closed back at that high. A fall it hasn't
  /// climbed back from yet isn't counted.
  private static func recoveries(closes: [Double], dates: [Date], size: Double) -> ([Recovery], (Date, Double, Double)?) {
    var done: [Recovery] = []
    var peak = closes[0]
    var current: (start: Date, deepest: Double)?
    for (close, date) in zip(closes, dates) {
      if var open = current {
        open.deepest = min(open.deepest, close / peak - 1)
        if close >= peak {
          done.append(Recovery(start: open.start, end: date, deepest: open.deepest))
          current = nil
          peak = close
        } else {
          current = open
        }
      } else if close > peak {
        peak = close
      } else if close <= peak * (1 - size) {
        current = (date, close / peak - 1)
      }
    }
    let open = current.map { ($0.start, $0.deepest, (closes.last ?? peak) / peak - 1) }
    return (done, open)
  }

  /// The average time back to the old high, in days.
  var averageDays: Int? {
    recoveries.isEmpty ? nil : recoveries.map(\.days).reduce(0, +) / recoveries.count
  }

  var monthName: String { Calendar.current.standaloneMonthSymbols[month - 1] }
  var upYears: Int { monthResults.filter { $0.change > 0 }.count }
  var averageMonth: Double? {
    monthResults.isEmpty ? nil : monthResults.map(\.change).reduce(0, +) / Double(monthResults.count)
  }

  var bestMonth: (month: Int, average: Double)? {
    monthAverages.max { $0.value < $1.value }.map { ($0.key, $0.value) }
  }

  var toughestMonth: (month: Int, average: Double)? {
    monthAverages.min { $0.value < $1.value }.map { ($0.key, $0.value) }
  }

  static func shortMonth(_ month: Int) -> String { Calendar.current.shortStandaloneMonthSymbols[month - 1] }

  /// "The last 4 times NVDA fell 20% from a high, it took 3 months on average to get back."
  func recoveryLine(symbol: String) -> String? {
    guard let averageDays else { return nil }
    let size = dipSize.formatted(.percent.precision(.fractionLength(0)))
    let time = Self.duration(days: averageDays)
    return recoveries.count == 1
      ? String(localized: "The last time \(symbol) fell \(size) from a high, it was back in \(time).")
      : String(localized: "The last \(recoveries.count) times \(symbol) fell \(size) from a high, it took \(time) on average to get back.")
  }

  /// "In December, MSFT rose in 4 of the last 5 years, +2.3% on average."
  func seasonLine(symbol: String, month: Int? = nil) -> String? {
    let month = month ?? self.month
    let results = results(for: month)
    guard results.count >= 3 else { return nil }
    let ups = results.filter { $0.change > 0 }.count
    let average = (results.map(\.change).reduce(0, +) / Double(results.count)).formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    let name = Calendar.current.standaloneMonthSymbols[month - 1]
    return String(localized: "In \(name), \(symbol) rose in \(ups) of the last \(results.count) years, \(average) on average.")
  }

  /// "Right now NVDA is 47% below its high, a fall like these, for 3 months so far."
  func currentLine(symbol: String) -> String? {
    guard let current else { return nil }
    let below = abs(current.belowHigh).formatted(.percent.precision(.fractionLength(0)))
    return String(localized: "Right now \(symbol) is \(below) below its high, in a fall like these for \(Self.duration(days: current.days)) so far.")
  }

  /// "41 days", or "5 months" once it's long.
  static func duration(days: Int) -> String {
    let components = days < 90 ? DateComponents(day: days) : DateComponents(month: Int((Double(days) / 30.4).rounded()))
    return DateComponentsFormatter.localizedString(from: components, unitsStyle: .full) ?? "\(days)"
  }
}

/// Years of weekly closes per stock, fetched once per launch and shared by the stock page and the daily brief.
@MainActor
enum LongHistory {
  private static var cache: [String: Quote] = [:]

  static func quote(for symbol: String) async -> Quote? {
    if let cached = cache[symbol] { return cached }
    guard let quote = try? await QuoteService().quote(for: symbol, fiveYears: true) else { return nil }
    cache[symbol] = quote
    return quote
  }

  static func insights(for symbol: String) async -> StockHistoryInsights? {
    guard let quote = await quote(for: symbol) else { return nil }
    var now = Date.now
    #if DEBUG
    if let day = QuoteService.marketingDate { now = day }
    #endif
    return StockHistoryInsights(closes: quote.closes, dates: quote.dates, now: now)
  }
}
