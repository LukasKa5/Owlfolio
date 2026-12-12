import Foundation

/// How much two ETFs own the same thing: for every company in both, the smaller of its two weights, added up. 60%
/// overlap means 60% of each fund's money sits in the same companies, so owning both spreads you less than it seems.
struct ETFOverlap {
  struct Shared: Identifiable {
    var name: String
    var first: Double
    var second: Double
    var id: String { name }
  }

  /// A company in one side only, with its weight there.
  struct Single: Identifiable {
    var name: String
    var weight: Double
    var id: String { name }
  }

  var overlap: Double
  var shared: [Shared]
  var firstOnly: [Single]
  var secondOnly: [Single]
  var onlyFirst: Int { firstOnly.count }
  var onlySecond: Int { secondOnly.count }

  init(_ a: ETFHoldings, _ b: ETFHoldings) {
    // The same normalizing as What You Really Own ("Microsoft Corp" and "MICROSOFT CORPORATION" are one company), so
    // a portfolio's own stocks meet the funds' holdings; ISINs aren't used, since a portfolio's stocks don't carry them.
    func key(_ company: ETFHoldings.Company) -> String { Exposure.normalized(company.name) }
    let second = Dictionary(b.holdings.map { (key($0), $0) }, uniquingKeysWith: { first, _ in first })
    let firstKeys = Set(a.holdings.map(key))
    shared = a.holdings.compactMap { company in
      guard let match = second[key(company)] else { return nil }
      return Shared(name: company.name, first: company.weight, second: match.weight)
    }
    .sorted { min($0.first, $0.second) > min($1.first, $1.second) }
    overlap = shared.reduce(0) { $0 + min($1.first, $1.second) }
    let sharedKeys = Set(a.holdings.map(key).filter { second[$0] != nil })
    firstOnly = a.holdings.filter { !sharedKeys.contains(key($0)) }.map { Single(name: $0.name, weight: $0.weight) }
      .sorted { $0.weight > $1.weight }
    secondOnly = b.holdings.filter { !firstKeys.contains(key($0)) }.map { Single(name: $0.name, weight: $0.weight) }
      .sorted { $0.weight > $1.weight }
  }
}
