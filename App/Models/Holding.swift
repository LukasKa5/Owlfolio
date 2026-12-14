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
  /// On the Watchlist tab. Setting alerts on a stock or saying you own it keeps it in Alerts and Portfolio without
  /// adding it here; only Add to Watchlist does. Older stocks were all on the watchlist, so the default is true.
  var isWatched: Bool = true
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

  /// One transaction in this stock: a buy or a sell, with its date, shares, price per share and fee, in the currency
  /// the stock trades in. Named Purchase from when only buys were kept; older data without a kind or fee reads as a buy
  /// without a fee.
  struct Purchase: Codable, Identifiable, Hashable {
    enum Kind: String, Codable { case buy, sell }

    var id = UUID()
    var date: Date
    var shares: Double
    var price: Double
    var kind: Kind = .buy
    var fee: Double = 0

    var isSell: Bool { kind == .sell }

    init(id: UUID = UUID(), date: Date, shares: Double, price: Double, kind: Kind = .buy, fee: Double = 0) {
      self.id = id
      self.date = date
      self.shares = shares
      self.price = price
      self.kind = kind
      self.fee = fee
    }

    init(from decoder: Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
      date = try container.decode(Date.self, forKey: .date)
      shares = try container.decode(Double.self, forKey: .shares)
      price = try container.decode(Double.self, forKey: .price)
      kind = try container.decodeIfPresent(Kind.self, forKey: .kind) ?? .buy
      fee = try container.decodeIfPresent(Double.self, forKey: .fee) ?? 0
    }
  }

  /// What a list of transactions comes to, replayed oldest first with sells taking the oldest shares first (FIFO), as
  /// brokers and tax offices do.
  struct Ledger {
    /// The shares still held.
    var shares = 0.0
    /// The average cost of the shares still held, fees included, or zero when no buy price is known.
    var averageCost = 0.0
    /// Gains and losses locked in by sells: proceeds after fees minus what those shares cost, fees included. Only sells
    /// whose shares all had a known buy price count.
    var realizedGain = 0.0
    /// Every fee paid.
    var fees = 0.0
    /// Whether any sell is in the list.
    var hasSells = false
    /// The realized gain or loss of each calendar year's sells, for the tax year.
    var realizedByYear: [Int: Double] = [:]

    init(_ transactions: [Purchase]) {
      var lots: [(shares: Double, cost: Double, known: Bool)] = []
      for transaction in transactions.sorted(by: { $0.date < $1.date }) where transaction.shares > 0 {
        fees += transaction.fee
        if transaction.isSell {
          hasSells = true
          var remaining = transaction.shares
          var cost = 0.0
          var known = true
          while remaining > 1e-9, !lots.isEmpty {
            let taken = min(remaining, lots[0].shares)
            cost += lots[0].shares > 0 ? lots[0].cost * taken / lots[0].shares : 0
            known = known && lots[0].known
            lots[0].cost -= lots[0].shares > 0 ? lots[0].cost * taken / lots[0].shares : 0
            lots[0].shares -= taken
            remaining -= taken
            if lots[0].shares <= 1e-9 { lots.removeFirst() }
          }
          let sold = transaction.shares - remaining
          if known, sold > 0, transaction.price > 0 {
            let gain = sold * transaction.price - transaction.fee - cost
            realizedGain += gain
            realizedByYear[Calendar.current.component(.year, from: transaction.date), default: 0] += gain
          }
        } else {
          lots.append((transaction.shares, transaction.shares * transaction.price + transaction.fee, transaction.price > 0))
        }
      }
      shares = lots.reduce(0) { $0 + $1.shares }
      let costed = lots.filter(\.known)
      let costedShares = costed.reduce(0) { $0 + $1.shares }
      averageCost = costedShares > 0 ? costed.reduce(0) { $0 + $1.cost } / costedShares : 0
    }

    /// The shares held at the end of a day, for history that only counts what was owned then.
    static func shares(in transactions: [Purchase], through date: Date) -> Double {
      transactions.filter { $0.date < date }.reduce(0) { $0 + ($1.isSell ? -$1.shares : $1.shares) }
    }
  }

  /// The transactions, oldest first. Setting them works out the shares still held, their average cost (FIFO, fees
  /// included) and the first purchase date; an empty list leaves the numbers the person typed.
  var purchases: [Purchase] {
    get {
      guard let purchasesData, let list = try? JSONDecoder().decode([Purchase].self, from: purchasesData) else { return [] }
      return list.sorted { $0.date < $1.date }
    }
    set {
      let list = newValue.filter { $0.shares > 0 }.sorted { $0.date < $1.date }
      purchasesData = list.isEmpty ? nil : try? JSONEncoder().encode(list)
      guard !list.isEmpty else { return }
      let ledger = Ledger(list)
      shares = ledger.shares
      averageCost = ledger.averageCost
      if let first = list.first?.date { addedAt = min(addedAt, first) }
    }
  }

  /// What the transactions come to, including what sells locked in.
  var ledger: Ledger { Ledger(purchases) }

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
