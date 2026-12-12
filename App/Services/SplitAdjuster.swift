import Foundation
import SwiftData

/// Keeps positions and alerts right through stock splits. Prices come split-adjusted, so after a 10-for-1 split the
/// price is a tenth of what it was; without this, the portfolio would show a 90% loss and every buy alert would fire.
/// When a stock the person follows splits, their shares are multiplied by the ratio, and their average cost and every
/// alert price divided by it, exactly once per split, before any alert is checked.
@MainActor
enum SplitAdjuster {
  /// Applies new splits and returns the ones it applied, for a short note to the person.
  @discardableResult
  static func apply(to holdings: [Holding], quotes: [String: Quote], now: Date = .now) -> [(symbol: String, ratio: Double)] {
    var done: [(String, Double)] = []
    for holding in holdings {
      let symbol = holding.symbol
      // The first time a stock is seen, only splits from now on count: whatever came before is already in the
      // numbers the person typed.
      guard let since = holding.splitsAppliedThrough else {
        holding.splitsAppliedThrough = now
        continue
      }
      let splits = (quotes[symbol]?.splits ?? []).filter { split in
        split.date > since && split.date <= now && split.ratio.isFinite && split.ratio > 0 && split.ratio != 1
          // Prices only move by the split once it's in the history the app reads.
          && split.ratio >= 0.001 && split.ratio <= 1000
      }
      guard !splits.isEmpty else { continue }
      let ratio = splits.reduce(1) { $0 * $1.ratio }
      adjust(holding, by: ratio)
      holding.splitsAppliedThrough = splits.map(\.date).max()
      done.append((symbol, ratio))
    }
    return done
  }

  /// One split applied to one stock: more shares at a lower cost, and every price the person set moved with it.
  static func adjust(_ holding: Holding, by ratio: Double) {
    guard ratio.isFinite, ratio > 0, ratio != 1 else { return }
    if !holding.purchases.isEmpty {
      // Each purchase splits too; the totals follow from them.
      holding.purchases = holding.purchases.map { Holding.Purchase(id: $0.id, date: $0.date, shares: $0.shares * ratio, price: $0.price / ratio) }
    } else {
      if holding.shares > 0 { holding.shares *= ratio }
      if holding.averageCost > 0 { holding.averageCost /= ratio }
    }
    for alert in holding.alerts ?? [] {
      alert.targetPrice /= ratio
      alert.upperPrice /= ratio
      alert.peakPrice /= ratio
      alert.priceAtCreation /= ratio
      alert.triggeredPrice = alert.triggeredPrice.map { $0 / ratio }
      alert.journalPrice /= ratio
    }
  }

  /// "NVDA split 10-for-1" or "XYZ did a 1-for-10 reverse split".
  static func note(symbol: String, ratio: Double) -> String {
    let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2))
    return ratio >= 1
      ? String(localized: "\(symbol) split \(ratio.formatted(number))-for-1. Your shares, cost and alerts are updated.")
      : String(localized: "\(symbol) did a 1-for-\((1 / ratio).formatted(number)) reverse split. Your shares, cost and alerts are updated.")
  }
}
