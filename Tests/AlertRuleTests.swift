import Foundation
import Testing
@testable import Dipwise

/// A quote with a flat year of closes, then whatever price the test needs.
func makeQuote(price: Double, previousClose: Double? = nil, closes: [Double]? = nil) -> Quote {
  Quote(symbol: "TEST", name: "Test Inc.", currency: "USD", price: price, previousClose: previousClose ?? price,
        closes: closes ?? (Array(repeating: 100, count: 260) + [price]), updatedAt: .now)
}

@Suite("Alert rules")
struct AlertRuleTests {
  @Test("A buy zone fires once the price falls to its top, and stays on inside it", arguments: [(95.0, true), (92.0, true), (95.01, false), (120.0, false)])
  func buyZone(price: Double, expected: Bool) {
    let rule = AlertRule(kind: .buyZone, lower: 90, upper: 95)
    #expect(rule.isMet(by: makeQuote(price: price)) == expected)
  }

  @Test("A sell zone fires once the price rises to its bottom", arguments: [(110.0, true), (130.0, true), (109.99, false)])
  func sellZone(price: Double, expected: Bool) {
    let rule = AlertRule(kind: .sellZone, lower: 110, upper: 120)
    #expect(rule.isMet(by: makeQuote(price: price)) == expected)
  }

  @Test("A stop loss is measured down from the cost")
  func stopLoss() {
    let rule = AlertRule(kind: .stopLoss, lower: 100, percent: 0.1)
    #expect(rule.isMet(by: makeQuote(price: 90)))
    #expect(!rule.isMet(by: makeQuote(price: 91)))
  }

  @Test("A profit target is measured up from the cost")
  func profitTarget() {
    let rule = AlertRule(kind: .profitTarget, lower: 100, percent: 0.25)
    #expect(rule.isMet(by: makeQuote(price: 125)))
    #expect(!rule.isMet(by: makeQuote(price: 124)))
  }

  @Test("A trailing stop follows the highest price seen")
  func trailingStop() {
    let rule = AlertRule(kind: .trailingStop, percent: 0.08, peak: 150)
    #expect(rule.isMet(by: makeQuote(price: 138)))
    #expect(!rule.isMet(by: makeQuote(price: 139)))
  }

  @Test("A big daily move counts in both directions")
  func dailyMove() {
    let rule = AlertRule(kind: .dailyMove, percent: 0.05)
    #expect(rule.isMet(by: makeQuote(price: 94, previousClose: 100)))
    #expect(rule.isMet(by: makeQuote(price: 106, previousClose: 100)))
    #expect(!rule.isMet(by: makeQuote(price: 102, previousClose: 100)))
  }

  @Test("Distance is zero once met and the true gap otherwise")
  func distance() throws {
    let rule = AlertRule(kind: .priceBelow, lower: 90)
    #expect(rule.distance(for: makeQuote(price: 90)) == 0)
    let away = try #require(rule.distance(for: makeQuote(price: 100)))
    #expect(abs(away - 0.1) < 0.0001)
  }

  @Test("A price of zero never reports a distance")
  func brokenQuote() {
    #expect(AlertRule(kind: .priceBelow, lower: 90).distance(for: makeQuote(price: 0)) == nil)
  }

  @Test("Crowd alerts say nothing without crowd data")
  func crowdWithoutData() {
    let rule = AlertRule(kind: .crowdBuying, level: 0.7)
    #expect(rule.isMet(by: makeQuote(price: 100), crowd: nil) == nil)
  }

  @Test("New alerts start out not firing, on every kind with a price level")
  func defaultsDontFireImmediately() {
    for kind in [AlertKind.buyZone, .sellZone, .priceBelow, .priceAbove, .profitTarget] {
      let rule = AlertRule.defaults(for: kind, price: 100, cost: 100)
      #expect(!rule.isMet(by: makeQuote(price: 100)), "\(kind) fired right after being set")
    }
  }

  @Test("Rules survive being saved and loaded")
  func codable() throws {
    let rule = AlertRule(kind: .sellZone, lower: 110, upper: 120, percent: 0.1, peak: 3, level: 2, days: 7)
    let copy = try JSONDecoder().decode(AlertRule.self, from: JSONEncoder().encode(rule))
    #expect(copy == rule)
  }
}

@Suite("Alert odds")
struct AlertOddsTests {
  /// A year of ordinary 1% days around the price.
  private func quote(price: Double, glitch: Bool = false) -> Quote {
    var closes = (0..<260).map { day in price * (1 + 0.01 * sin(Double(day))) }
    if glitch { closes[100] = 0; closes[150] = price * 3 }
    return makeQuote(price: price, closes: closes + [price])
  }

  @Test("A stop loss far below the price is unlikely, not certain")
  func stopLossFarBelow() throws {
    let rule = AlertRule(kind: .stopLoss, lower: 368.78, percent: 0.1)
    let odds = try #require(AlertOdds(rule: rule, quote: quote(price: 573.72)))
    #expect(odds.monthChance < 0.01)
  }

  @Test("Bad closes in the history don't make a far target look certain")
  func glitchedHistory() throws {
    let rule = AlertRule(kind: .priceBelow, lower: 400)
    let odds = try #require(AlertOdds(rule: rule, quote: quote(price: 573.72, glitch: true)))
    #expect(odds.monthChance < 0.01)
  }

  @Test("A sell level above the price waits for a rise")
  func sellAbove() throws {
    let rule = AlertRule(kind: .priceAbove, lower: 580)
    let odds = try #require(AlertOdds(rule: rule, quote: quote(price: 573.72)))
    #expect(odds.monthChance > 0.2 && odds.monthChance < 0.99)
  }
}
