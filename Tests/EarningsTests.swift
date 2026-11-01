import Foundation
import Testing
@testable import Dipwise

@Suite("Earnings")
struct EarningsTests {
  private func day(_ offset: Int) -> Date {
    Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000)).addingTimeInterval(Double(offset) * 86_400)
  }

  /// A quote over 10 sessions, flat at 100, with a 10% fall on session 5.
  private func quote() -> Quote {
    var q = makeQuote(price: 90, closes: [100, 100, 100, 100, 100, 90, 90, 90, 90, 90])
    q.dates = (0..<10).map(day)
    return q
  }

  private let later = Date(timeIntervalSince1970: 1_800_000_000)

  @Test("Surprise is measured against the estimate, including negative estimates")
  func surprise() {
    #expect(abs((EarningsReport(date: day(0), estimate: 2, actual: 2.2).surprise ?? 0) - 0.1) < 0.0001)
    #expect(abs((EarningsReport(date: day(0), estimate: -1, actual: -0.5).surprise ?? 0) - 0.5) < 0.0001)
    #expect(EarningsReport(date: day(0), estimate: 2).surprise == nil)
  }

  @Test("A report after the close is judged by the next session, one before the open by that day")
  func moves() {
    let after = EarningsHistory(reports: [EarningsReport(date: day(4), time: "After Hours", estimate: 1, actual: 1)])
    let before = EarningsHistory(reports: [EarningsReport(date: day(5), time: "Before Open", estimate: 1, actual: 1)])
    #expect(abs((after.moves(quote: quote()).first ?? 0) + 0.1) < 0.0001)
    #expect(abs((before.moves(quote: quote()).first ?? 0) + 0.1) < 0.0001)
  }

  @Test("Reach counts only falls big enough for a buy zone")
  func reach() throws {
    let history = EarningsHistory(reports: [EarningsReport(date: day(4), time: "After Hours", estimate: 1, actual: 1),
                                            EarningsReport(date: day(7), time: "After Hours", estimate: 1, actual: 1)])
    let near = try #require(history.reach(of: AlertRule(kind: .priceBelow, lower: 85), quote: quote()))
    #expect(near.hits == 1 && near.total == 2)
    let far = try #require(history.reach(of: AlertRule(kind: .priceBelow, lower: 60), quote: quote()))
    #expect(far.hits == 0)
  }

  @Test("The next report is the soonest unreported one")
  func next() {
    let history = EarningsHistory(reports: [EarningsReport(date: day(40), estimate: 1), EarningsReport(date: day(10), estimate: 1),
                                            EarningsReport(date: day(-10), estimate: 1, actual: 1)])
    #expect(history.next(after: day(0))?.date == day(10))
  }

  @Test("The outlook counts only positions reporting in the window")
  func outlook() {
    let histories = ["A": EarningsHistory(reports: [EarningsReport(date: day(5), estimate: 1)]),
                     "B": EarningsHistory(reports: [EarningsReport(date: day(40), estimate: 1)])]
    let outlook = EarningsOutlook.make(positions: [("A", 600, 0.6, quote()), ("B", 400, 0.4, quote())], histories: histories, now: day(0))
    #expect(outlook.items.map(\.symbol) == ["A"])
    #expect(outlook.exposure == 0.6)
  }
}
