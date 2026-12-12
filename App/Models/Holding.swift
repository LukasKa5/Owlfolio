import Foundation
import SwiftData

/// A stock the user owns or watches. Shares of zero means it's watch-only.
@Model
final class Holding {
  var symbol: String = ""
  var name: String = ""
  var shares: Double = 0
  /// Average purchase price per share, or zero when unknown.
  var averageCost: Double = 0
  var addedAt: Date = Date.now
  /// The latest stock split already applied to the shares, cost and alerts (or when splits started being watched).
  /// Stored with the holding, so it syncs and a split is never applied twice on two devices.
  var splitsAppliedThrough: Date?
  /// Every purchase, when the person keeps them: each lot's date, shares and price, as JSON. Optional, so a holding with
  /// one number for shares and one for the average cost works as it always has. With purchases, `shares`,
  /// `averageCost` and `addedAt` are worked out from them (see `purchases`), so everything else reads them unchanged.
  var purchasesData: Data?
  @Relationship(deleteRule: .cascade, inverse: \PriceAlert.holding)
  var alerts: [PriceAlert]? = []

  init(symbol: String, name: String, shares: Double = 0, averageCost: Double = 0) {
    self.symbol = symbol
    self.name = name
    self.shares = shares
    self.averageCost = averageCost
    // Numbers entered now already include every split so far.
    splitsAppliedThrough = .now
  }

  /// One purchase of this stock.
  struct Purchase: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var shares: Double
    var price: Double
  }

  /// The purchases, oldest first. Setting them works out the shares, the share-weighted average price and the first
  /// purchase date; an empty list leaves the numbers the person typed.
  var purchases: [Purchase] {
    get {
      guard let purchasesData, let list = try? JSONDecoder().decode([Purchase].self, from: purchasesData) else { return [] }
      return list.sorted { $0.date < $1.date }
    }
    set {
      let list = newValue.filter { $0.shares > 0 }.sorted { $0.date < $1.date }
      purchasesData = list.isEmpty ? nil : try? JSONEncoder().encode(list)
      guard !list.isEmpty else { return }
      let total = list.reduce(0) { $0 + $1.shares }
      shares = total
      let paid = list.filter { $0.price > 0 }
      let paidShares = paid.reduce(0) { $0 + $1.shares }
      averageCost = paidShares > 0 ? paid.reduce(0) { $0 + $1.shares * $1.price } / paidShares : 0
      if let first = list.first?.date { addedAt = min(addedAt, first) }
    }
  }

  var activeAlerts: [PriceAlert] {
    (alerts ?? []).filter(\.isActive).sorted { $0.createdAt < $1.createdAt }
  }

  /// The one buy plan for this stock: a buy zone or an exact buy price.
  var buyZone: PriceAlert? { activeAlerts.first { $0.kind == .buyZone || $0.kind == .priceBelow } }
  /// The one sell plan for this stock: a sell zone or an exact sell price.
  var sellZone: PriceAlert? { activeAlerts.first { $0.kind == .sellZone || $0.kind == .priceAbove } }
  /// Smart alerts beyond the buy and sell plan.
  var smartAlerts: [PriceAlert] { activeAlerts.filter { $0.kind.isSmart } }

  var isOwned: Bool { shares > 0 }

  func value(at price: Double) -> Double { shares * price }

  var costBasis: Double { shares * averageCost }

  /// Unrealized gain as a fraction of cost, when the cost is known.
  func gain(at price: Double) -> Double? {
    guard averageCost > 0, shares > 0 else { return nil }
    return price / averageCost - 1
  }
}
