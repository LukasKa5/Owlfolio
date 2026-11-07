import Foundation

/// The S&P 500, followed through SPY, used by alerts that compare a stock with the market.
enum Benchmark {
  static let symbol = "SPY"
  nonisolated(unsafe) static var quote: Quote? = TargetSnapshotStore.loadQuotes()[symbol]
}
