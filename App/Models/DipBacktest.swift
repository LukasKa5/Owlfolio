import Foundation

/// "If you'd bought every dip": the past year played back with one simple habit. Every time the stock closes a set
/// percentage below its highest close since the last buy, buy the same amount; after a buy, the next one waits for
/// another fall of that size. Dips deep under a zone count too, and a stock that keeps falling is bought again on the
/// way down. Compared with buying the same amount every month, and with putting it all in a year ago.
struct DipBacktest {
  struct Buy: Identifiable {
    var index: Int
    var date: Date
    var price: Double
    var id: Int { index }
  }

  /// The quick choices; any whole percentage in `range` works too.
  static let presets: [Double] = [0.05, 0.10, 0.15]
  /// The dip sizes people can choose: shallower is noise, deeper hardly ever happens in a year.
  static let range: ClosedRange<Double> = 0.02...0.40

  var symbol: String
  /// How far below its recent high the stock has to close before a buy, 0.10 for 10%.
  var dip: Double
  var closes: [Double]
  var buys: [Buy]
  /// The average price paid across every dip buy.
  var averagePrice: Double?
  /// What every dip buy together is worth today, against what went in.
  var dipReturn: Double?
  /// Buying the same amount on the first trading day of every month instead.
  var monthlyReturn: Double?
  /// Everything in at the first close of the year.
  var lumpReturn: Double

  /// Nil without a year's worth of closes to play back.
  init?(symbol: String, quote: Quote, dip: Double, sessions: Int = 252) {
    let closes = Array(quote.closes.suffix(sessions))
    guard closes.count >= 60, let first = closes.first, let current = closes.last, first > 0, current > 0 else { return nil }
    let dates = quote.dates.count >= closes.count ? Array(quote.dates.suffix(closes.count)) : []
    self.symbol = symbol
    self.dip = min(Self.range.upperBound, max(Self.range.lowerBound, dip))
    self.closes = closes
    lumpReturn = current / first - 1

    var buys: [Buy] = []
    var high = first
    // Today's close is where the result is measured, not a day to buy.
    for (index, close) in closes.enumerated().dropLast() {
      high = max(high, close)
      if close <= high * (1 - self.dip) {
        buys.append(Buy(index: index, date: dates.indices.contains(index) ? dates[index] : .now, price: close))
        // The next buy waits for another fall of the same size from here or from a new high.
        high = close
      }
    }
    self.buys = buys
    dipReturn = Self.result(of: buys.map(\.price), today: current)
    averagePrice = buys.isEmpty ? nil : Double(buys.count) / buys.map { 1 / $0.price }.reduce(0, +)

    var monthly: [Double] = []
    var month: Int?
    for (index, close) in closes.enumerated().dropLast() where dates.indices.contains(index) {
      let thisMonth = Calendar.current.component(.month, from: dates[index])
      if thisMonth != month {
        monthly.append(close)
        month = thisMonth
      }
    }
    monthlyReturn = Self.result(of: monthly, today: current)
  }

  /// The return of putting the same amount in at each of these prices, valued at today's.
  private static func result(of prices: [Double], today: Double) -> Double? {
    guard !prices.isEmpty else { return nil }
    let shares = prices.map { 1 / $0 }.reduce(0, +)
    return shares * today / Double(prices.count) - 1
  }
}
