import Foundation

/// Your portfolio mix next to another member's: how much of your money sits in the same stocks, what each of you owns
/// that the other doesn't, and how both mixes did over the past year. Weights only, like everything in the flock.
struct PortfolioComparison: Hashable {
  struct Shared: Hashable, Identifiable {
    var symbol: String
    var mine: Double
    var theirs: Double
    var id: String { symbol }
  }

  var mine: FlockPortfolio
  var theirs: FlockPortfolio
  /// 0–1: the part of both portfolios that's the same, the sum of the smaller weight of every shared stock.
  var overlap: Double
  var shared: [Shared]
  var onlyTheirs: [FlockPortfolio.Position]
  var onlyMine: [FlockPortfolio.Position]

  init(mine: FlockPortfolio, theirs: FlockPortfolio) {
    self.mine = mine
    self.theirs = theirs
    let theirWeights = Dictionary(theirs.positions.map { ($0.symbol, $0.weight) }, uniquingKeysWith: +)
    let myWeights = Dictionary(mine.positions.map { ($0.symbol, $0.weight) }, uniquingKeysWith: +)
    shared = mine.positions.compactMap { position in
      theirWeights[position.symbol].map { Shared(symbol: position.symbol, mine: position.weight, theirs: $0) }
    }
    .sorted { min($0.mine, $0.theirs) > min($1.mine, $1.theirs) }
    overlap = min(1, shared.reduce(0) { $0 + min($1.mine, $1.theirs) })
    onlyTheirs = theirs.positions.filter { myWeights[$0.symbol] == nil }
    onlyMine = mine.positions.filter { theirWeights[$0.symbol] == nil }
  }

  /// How much better (positive) or worse their mix did than yours over 12 months.
  var returnGap: Double? {
    guard let theirs = theirs.yearReturn, let mine = mine.yearReturn else { return nil }
    return theirs - mine
  }

  /// The members whose mix is most like yours, most alike first. Your own shared portfolio is left out.
  static func twins(of mine: FlockPortfolio, among portfolios: [FlockPortfolio], limit: Int = 3) -> [PortfolioComparison] {
    portfolios
      .filter { $0.installID != mine.installID && $0.positions.count >= FlockInsights.minimumHoldings }
      .map { PortfolioComparison(mine: mine, theirs: $0) }
      .filter { $0.overlap > 0.05 }
      .sorted { $0.overlap > $1.overlap }
      .prefix(limit)
      .map { $0 }
  }
}
