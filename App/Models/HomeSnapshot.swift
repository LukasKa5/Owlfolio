import Foundation

/// Home's portfolio and chart line, kept between redraws and rebuilt only when what they're made from changes.
struct HomeSnapshot {
  struct Key: Hashable {
    var updated: Date?
    var intraday: Int
    var currency: String
    var rates: Int
    var period: ChartPeriod
    var holdings: Int
  }

  var key: Key
  var summary: PortfolioSummary
  var history: (values: [Double], dates: [Date])

  /// The chart's line for a period: the portfolio's values, at most 180 points. A phone can't show more than that
  /// across a card, and a year of daily closes drawn as a line and an area made every redraw of the chart slow.
  static func line(_ summary: PortfolioSummary, period: ChartPeriod) -> (values: [Double], dates: [Date]) {
    let history = HomeView.withFallback(summary.history(period: period), value: summary.totalValue,
                                        isToday: period == .preset(.day),
                                        awaiting: summary.positions.contains { $0.quote.isAwaitingSession })
    return thinned(history, to: 180)
  }

  /// Keeps every n-th point plus the lowest, the highest and the last, so the shape and today's value stay exact.
  static func thinned(_ series: (values: [Double], dates: [Date]), to limit: Int) -> (values: [Double], dates: [Date]) {
    let count = series.values.count
    guard count > limit, series.dates.count == count else { return series }
    let step = Double(count - 1) / Double(limit - 1)
    var keep = Set((0..<limit).map { min(count - 1, Int((Double($0) * step).rounded())) })
    if let low = series.values.indices.min(by: { series.values[$0] < series.values[$1] }) { keep.insert(low) }
    if let high = series.values.indices.max(by: { series.values[$0] < series.values[$1] }) { keep.insert(high) }
    keep.insert(count - 1)
    let indices = keep.sorted()
    return (indices.map { series.values[$0] }, indices.map { series.dates[$0] })
  }
}
