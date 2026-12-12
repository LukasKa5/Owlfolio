import Foundation
import Testing
@testable import Dipwise

@Suite("Flock sentiment")
struct FlockSentimentTests {
  @Test("The index follows the mood but doesn't swing on one day")
  func smoothed() throws {
    let sentiment = try #require(FlockSentiment.make(from: [
      FlockCheckIn(day: "2026-10-29", feeling: .greedy, action: .holding),
      FlockCheckIn(day: "2026-10-30", feeling: .greedy, action: .buying),
      FlockCheckIn(day: "2026-10-30", feeling: .fearful, action: .selling),
    ]))
    // Yesterday was 100 and today averages 50: the index moves toward 50 without jumping there.
    #expect(sentiment.score < 100 && sentiment.score > 50)
    #expect(sentiment.today?.count == 2)
  }

  @Test("What people do weighs the latest day most")
  func actions() throws {
    let sentiment = try #require(FlockSentiment.make(from: [
      FlockCheckIn(day: "2026-10-29", feeling: .calm, action: .holding),
      FlockCheckIn(day: "2026-10-30", feeling: .calm, action: .buying),
    ]))
    #expect((sentiment.actions[.buying] ?? 0) > (sentiment.actions[.holding] ?? 0))
    #expect(abs(sentiment.actions.values.reduce(0, +) - 1) < 0.0001)
  }

  @Test("No check-ins means no index")
  func empty() {
    #expect(FlockSentiment.make(from: []) == nil)
  }

  @Test("Labels cover the whole scale", arguments: [(0.0, "Extreme fear"), (39.0, "Fear"), (50.0, "Neutral"), (79.0, "Greed"), (100.0, "Extreme greed")])
  func labels(score: Double, label: String) {
    #expect(FlockSentiment.label(for: score) == String(localized: String.LocalizationValue(label)))
  }
}

@Suite("Market clock")
struct MarketClockTests {
  private func newYork(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
  }

  @Test("Open on a weekday during the session")
  func open() {
    #expect(MarketClock.isOpen(at: newYork(2026, 10, 27, 10)))
    #expect(MarketClock.isOpen(at: newYork(2026, 10, 27, 15, 59)))
  }

  @Test("Closed before the bell, after it, and on weekends")
  func closed() {
    #expect(!MarketClock.isOpen(at: newYork(2026, 10, 27, 9, 29)))
    #expect(!MarketClock.isOpen(at: newYork(2026, 10, 27, 16, 1)))
    #expect(!MarketClock.isOpen(at: newYork(2026, 10, 31, 12)))
  }
}

@Suite("Outfits and achievements")
struct OutfitTests {
  @Test("No achievement awards two outfits")
  func uniqueRewards() {
    let ids = DippyOutfit.allCases.compactMap(\.achievementID)
    #expect(Set(ids).count == ids.count)
  }

  @Test("Every outfit that's earned has a title")
  func titles() {
    for outfit in DippyOutfit.allCases { #expect(!outfit.title.isEmpty, "\(outfit) has no title") }
  }

  @Test("Flags come with Pro, and there are 16")
  func flags() {
    #expect(DippyOutfit.flags.count == 16)
    for flag in DippyOutfit.flags {
      #expect(flag.requiresPro)
      #expect(flag.achievementID == nil)
    }
  }

  @Test("A hat always fits inside Dippy's frame")
  func extent() {
    for outfit in DippyOutfit.allCases {
      guard let extent = outfit.extent else { continue }
      #expect(OwlMark.bounds(for: outfit).contains(extent))
    }
  }
}

@Suite("Portfolio risk")
@MainActor
struct PortfolioRiskTests {
  private func summary(closes: [Double], shares: Double = 10) -> PortfolioSummary {
    let holding = Holding(symbol: "TEST", name: "Test Inc.", shares: shares, averageCost: 100)
    let dates = closes.indices.map { Date(timeIntervalSince1970: Double($0) * 86_400) }
    var quote = makeQuote(price: closes.last ?? 0, closes: closes)
    quote.dates = dates
    return PortfolioSummary(holdings: [holding], quotes: ["TEST": quote], baseCurrency: "USD", convert: { value, _ in value })
  }

  @Test("Biggest fall is measured from the peak")
  func drawdown() throws {
    let closes = Array(repeating: 100.0, count: 40) + [200, 100, 150]
    let risk = try #require(PortfolioRisk.make(summary: summary(closes: closes), benchmark: nil))
    #expect(abs(risk.maxDrawdown + 0.5) < 0.0001)
    #expect(abs(risk.worstDay + 0.5) < 0.0001)
  }

  @Test("A stock that moves exactly like the market has a beta of 1")
  func beta() throws {
    let closes = (0..<100).map { 100 + 10 * sin(Double($0) / 3) }
    let risk = try #require(PortfolioRisk.make(summary: summary(closes: closes), benchmark: makeQuote(price: closes.last!, closes: closes)))
    #expect(abs((risk.beta ?? 0) - 1) < 0.0001)
  }

  @Test("A single stock is all of the portfolio, and the verdict says so")
  func concentration() throws {
    let closes = (0..<100).map { 100 + Double($0) }
    let risk = try #require(PortfolioRisk.make(summary: summary(closes: closes), benchmark: nil))
    #expect(risk.largest?.symbol == "TEST")
    #expect(risk.largest?.weight == 1)
    #expect(risk.verdict.contains("TEST"))
  }

  @Test("Too little history gives no numbers rather than wrong ones")
  func tooShort() {
    #expect(PortfolioRisk.make(summary: summary(closes: [100, 101, 102]), benchmark: nil) == nil)
  }
}

@Suite("You vs the market")
@MainActor
struct MarketMatchupTests {
  private func quote(_ closes: [Double]) -> Quote {
    var quote = makeQuote(price: closes.last ?? 0, closes: closes)
    quote.dates = closes.indices.map { Date(timeIntervalSince1970: 1_700_000_000 + Double($0) * 86_400) }
    return quote
  }

  private func matchup(mine: [Double], market: [Double]) throws -> MarketMatchup {
    let holding = Holding(symbol: "TEST", name: "Test Inc.", shares: 1, averageCost: 100)
    let summary = PortfolioSummary(holdings: [holding], quotes: ["TEST": quote(mine)], baseCurrency: "USD", convert: { value, _ in value })
    return try #require(MarketMatchup(portfolio: summary.history(sessions: 260), benchmark: quote(market), positions: summary.positions))
  }

  @Test("Doubling while the market rises half as much is 100% against 50%")
  func returns() throws {
    let mine = (0...100).map { 100 + Double($0) }
    let market = (0...100).map { 100 + Double($0) / 2 }
    let result = try matchup(mine: mine, market: market).returns(.year)
    #expect(abs(result.you - 1) < 0.0001)
    #expect(abs(result.market - 0.5) < 0.0001)
  }

  @Test("Moving exactly like the market captures 100% of its falls and rises")
  func capture() throws {
    let closes = (0..<120).map { 100 + 10 * sin(Double($0) / 3) }
    let capture = try #require(try matchup(mine: closes, market: closes).capture)
    #expect(abs(capture.down - 1) < 0.0001)
    #expect(abs(capture.up - 1) < 0.0001)
  }

  @Test("The only stock explains the whole gap")
  func contribution() throws {
    let mine = (0...100).map { 100 + Double($0) }
    let market = Array(repeating: 100.0, count: 101)
    let item = try #require(try matchup(mine: mine, market: market).contributions(.year).first)
    #expect(abs(item.points - 1) < 0.0001)
  }
}

@Suite("Home chart")
struct HomeChartTests {
  @Test("Thinning a year keeps today's value, the high and the low, and stays within the limit")
  func thinning() {
    let values: [Double] = (0..<260).map { index in
      let wave: Double = 20 * sin(Double(index) / 9)
      let spike: Double = index == 137 ? 60 : 0
      return 100 + wave + spike
    }
    let dates = values.indices.map { Date(timeIntervalSince1970: Double($0) * 86_400) }
    let thin = HomeSnapshot.thinned((values, dates), to: 120)
    #expect(thin.values.count <= 123)
    #expect(thin.values.last == values.last)
    #expect(thin.values.max() == values.max())
    #expect(thin.values.min() == values.min())
    #expect(thin.dates == thin.dates.sorted())
  }
}

@Suite("Ask Dippy without Apple Intelligence")
struct DippyFAQTests {
  @Test("Common questions get an answer and a place to go", arguments: [
    ("Why am I not getting alerts?", DippyAction.settingsAlerts),
    ("How do I restore Pro on my new phone?", DippyAction.settingsProfile),
    ("How do I import from my broker?", DippyAction.settingsPortfolio),
  ])
  func reply(question: String, action: DippyAction) {
    #expect(DippyFAQ.reply(for: question).action == action)
  }
}

@Suite("Achievement levels")
struct AchievementLevelTests {
  @Test("The outfit comes with the first level; harder levels add stars until mastered")
  func levels() {
    var badge = Achievement(id: "flock-voice", title: "", detail: "", explanation: "", systemImage: "", current: 9, goal: 10, more: [50, 200])
    #expect(!badge.isUnlocked && badge.level == 0)
    badge.current = 12
    #expect(badge.isUnlocked && badge.level == 1 && !badge.isMastered)
    #expect(abs(badge.progress - 12.0 / 50) < 0.0001)
    badge.current = 250
    #expect(badge.isMastered && badge.progress == 1)
  }
}

@Suite("Stock splits")
@MainActor
struct SplitTests {
  private func holding(shares: Double, cost: Double, appliedThrough: Date?) -> Holding {
    let holding = Holding(symbol: "NVDA", name: "NVIDIA", shares: shares, averageCost: cost)
    holding.splitsAppliedThrough = appliedThrough
    return holding
  }

  private func quote(splits: [StockSplit]) -> Quote {
    Quote(symbol: "NVDA", name: "NVIDIA", currency: "USD", price: 120, previousClose: 118, closes: [118, 120], splits: splits, updatedAt: .now)
  }

  @Test("A 10-for-1 split multiplies shares and divides the cost, once")
  func appliesOnce() {
    let start = Date.now.addingTimeInterval(-10 * 86_400)
    let item = holding(shares: 5, cost: 1_000, appliedThrough: start)
    let quotes = ["NVDA": quote(splits: [StockSplit(date: .now.addingTimeInterval(-86_400), ratio: 10)])]
    let first = SplitAdjuster.apply(to: [item], quotes: quotes)
    #expect(first.count == 1)
    #expect(item.shares == 50)
    #expect(item.averageCost == 100)
    let second = SplitAdjuster.apply(to: [item], quotes: quotes)
    #expect(second.isEmpty)
    #expect(item.shares == 50)
  }

  @Test("Splits from before the person entered their numbers are never applied")
  func ignoresOldSplits() {
    let item = holding(shares: 5, cost: 100, appliedThrough: nil)
    let quotes = ["NVDA": quote(splits: [StockSplit(date: .now.addingTimeInterval(-86_400), ratio: 10)])]
    #expect(SplitAdjuster.apply(to: [item], quotes: quotes).isEmpty)
    #expect(item.shares == 5)
    #expect(item.splitsAppliedThrough != nil)
  }

  @Test("A reverse split and nonsense ratios")
  func reverseAndInvalid() {
    let start = Date.now.addingTimeInterval(-10 * 86_400)
    let item = holding(shares: 100, cost: 2, appliedThrough: start)
    let quotes = ["NVDA": quote(splits: [StockSplit(date: .now.addingTimeInterval(-3 * 86_400), ratio: .nan),
                                         StockSplit(date: .now.addingTimeInterval(-2 * 86_400), ratio: 0),
                                         StockSplit(date: .now.addingTimeInterval(-86_400), ratio: 0.1)])]
    SplitAdjuster.apply(to: [item], quotes: quotes)
    #expect(abs(item.shares - 10) < 0.000_001)
    #expect(abs(item.averageCost - 20) < 0.000_001)
  }
}

@Suite("Countries in Allocation")
struct CountryShareTests {
  @Test("Stocks count for where they trade, ETFs spread over their countries, unknown ETFs as Other")
  func shares() {
    let fund = ETFHoldings(symbol: "URTH", basedOn: nil, asOf: nil, holdings: [],
                           countries: [.init(code: "US", weight: 0.7), .init(code: "JP", weight: 0.1)])
    let result = Exposure.countryShares(positions: [("SAP.DE", 0.2, false), ("URTH", 0.6, true), ("VWRL.L", 0.2, true)],
                                        holdings: ["URTH": fund])
    let byCode = Dictionary(uniqueKeysWithValues: result.map { ($0.code, $0.share) })
    #expect(abs((byCode["DE"] ?? 0) - 0.2) < 0.0001)
    #expect(abs((byCode["US"] ?? 0) - 0.525) < 0.0001)
    #expect(abs((byCode["JP"] ?? 0) - 0.075) < 0.0001)
    #expect(abs((byCode[""] ?? 0) - 0.2) < 0.0001)
    #expect(abs(result.reduce(0) { $0 + $1.share } - 1) < 0.0001)
  }
}

@Suite("Winter Dippy")
struct WinterTests {
  @Test("The Christmas hat is Pro's, the last outfit before the country caps")
  func christmasHat() {
    #expect(DippyOutfit.christmasHat.requiresPro)
    #expect(DippyOutfit.reward(for: "winter") == .christmasHat)
    let hats = DippyOutfit.allCases.filter { $0.flag == nil }
    #expect(hats.last == .christmasHat)
  }
}
