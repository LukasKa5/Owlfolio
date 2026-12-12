import Foundation

/// What Dippy knows about the user right now, worked out from their own portfolio on the device: the numbers he quotes
/// and the questions he answers himself, exactly, before the language model is asked anything. A question about the
/// user's own money always gets their real numbers, never a guess and never "go and look".
struct DippyBrain {
  var summary: PortfolioSummary
  var holdings: [Holding]
  var format: (Double) -> String
  var isPro: Bool
  var streak: Int

  private var percent: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)) }
  private var signed: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)).sign(strategy: .always()) }

  // MARK: Questions answered from the numbers

  private enum Intent: CaseIterable {
    case dividends, value, today, best, worst, closest, alertsCount, biggest, ret
  }

  private static let keywords: [Intent: [String]] = [
    .dividends: ["dividend", "income", "passive", "payout", "dividende", "dividendo", "dividende", "配当", "배당", "dividendos", "einkommen"],
    .value: ["worth", "how much do i have", "total value", "portfolio value", "how big", "wert", "valor", "valeur", "valore"],
    .today: ["today", "how am i doing", "how's my portfolio", "how is my portfolio", "heute", "hoy", "aujourd", "oggi", "hoje"],
    .best: ["best", "top performer", "winner", "biggest gain", "beste", "mejor", "meilleur", "migliore", "melhor"],
    .worst: ["worst", "loser", "biggest loss", "down the most", "schlechteste", "peor", "pire", "peggiore", "pior"],
    .closest: ["closest", "next alert", "near my zone", "close to", "about to fire", "nächste", "más cerca", "plus proche"],
    .alertsCount: ["how many alerts", "my alerts", "alert limit", "wie viele alarme"],
    .biggest: ["biggest position", "largest", "most of my money", "größte"],
    .ret: ["total return", "profit", "gain overall", "made so far", "rendite", "gewinn", "rentabilidad", "rendement"],
  ]

  /// An exact answer from the user's own numbers, with the place that shows more, or nil to let Dippy's model answer.
  func answer(_ question: String) -> (text: String, action: DippyAction?)? {
    let lower = question.lowercased()
    var intent: Intent?
    var bestScore = 0
    for candidate in Intent.allCases {
      let words: [String] = Self.keywords[candidate] ?? []
      let score: Int = words.filter { lower.contains($0) }.reduce(0) { $0 + $1.count }
      if score > bestScore { bestScore = score; intent = candidate }
    }
    guard let intent else { return nil }
    guard summary.hasPositions || intent == .closest || intent == .alertsCount else {
      return (String(localized: "Add the shares you own to a stock and I'll know your portfolio: its value, return and dividends. Open any stock and tap Add Position."), .addStock)
    }
    switch intent {
    case .dividends:
      let yearly = summary.annualDividendIncome
      guard yearly > 0 else {
        return (String(localized: "None of your stocks pay a dividend right now. Dividend payers show their yield under Key Numbers on their page."), .portfolio)
      }
      let payers = summary.positions.filter { $0.annualDividend > 0 }.sorted { $0.annualDividend > $1.annualDividend }
      let top = payers.prefix(2).map(\.holding.symbol).formatted(.list(type: .and))
      var text = String(localized: "Your stocks pay you about \(format(yearly)) a year, \(format(yearly / 12)) a month on average, a yield of \(summary.dividendYield.formatted(percent)). Most of it comes from \(top).")
      if let next = summary.upcomingPayments.first {
        text += " " + String(localized: "Next up: \(next.symbol) around \(next.date.formatted(.dateTime.day().month())), about \(format(next.amount)).")
      }
      return (text, isPro ? .incomePlanner : .portfolio)
    case .value:
      var text = String(localized: "Your portfolio is worth \(format(summary.totalValue)) across \(summary.positions.count) positions.")
      if let ret = summary.totalReturn {
        text += " " + String(localized: "That's \(ret.formatted(signed)) on what you paid.")
      }
      return (text, .portfolio)
    case .today:
      let day = summary.dayChange
      let movers = summary.positions.sorted { $0.quote.change > $1.quote.change }
      var text = String(localized: "Today you're \(day.formatted(signed)), \(day >= 0 ? "+" : "")\(format(summary.dayChangeAmount)).")
      if let up = movers.first, let down = movers.last, up.id != down.id {
        text += " " + String(localized: "\(up.holding.symbol) leads with \(up.quote.change.formatted(signed)), \(down.holding.symbol) trails at \(down.quote.change.formatted(signed)).")
      }
      return (text, .home)
    case .best, .worst:
      let ranked = summary.positions.filter { $0.totalReturn != nil }.sorted { ($0.totalReturn ?? 0) > ($1.totalReturn ?? 0) }
      guard let pick = intent == .best ? ranked.first : ranked.last, let ret = pick.totalReturn else {
        return (String(localized: "Add what you paid to your positions and I'll tell you which one is doing best."), .portfolio)
      }
      let text = intent == .best
        ? String(localized: "\(pick.holding.symbol) is your best: \(ret.formatted(signed)) since you bought, worth \(format(pick.value)) now.")
        : String(localized: "\(pick.holding.symbol) is your toughest: \(ret.formatted(signed)) since you bought, worth \(format(pick.value)) now. Its page shows how it bounced back after past falls.")
      return (text, .portfolio)
    case .closest:
      guard let alert = summary.nearestAlerts.first, let quote = summary.quotes[alert.symbol], let distance = alert.distance(for: quote) else {
        return (String(localized: "You don't have a plan yet. Open a stock, tap Add Alerts and drag the green buy zone where you'd happily buy."), .alerts)
      }
      let text = distance == 0
        ? String(localized: "\(alert.symbol) is in your \(alert.kind.title.lowercased()) right now.")
        : String(localized: "\(alert.symbol) is closest: \(distance.formatted(percent)) from your \(alert.kind.title.lowercased()). I'll tap you the moment it gets there.")
      return (text, .alerts)
    case .alertsCount:
      let count = holdings.flatMap(\.activeAlerts).count
      let text = isPro
        ? String(localized: "You have \(count) active alerts. With Pro there's no limit.")
        : String(localized: "You have \(count) of your 10 free alerts active. Pro makes them unlimited.")
      return (text, .alerts)
    case .biggest:
      guard let big = summary.biggestPosition else { return nil }
      return (String(localized: "\(big.holding.symbol) is your biggest position: \(format(big.value)), \(big.weight.formatted(.percent.precision(.fractionLength(0)))) of your portfolio."), .portfolio)
    case .ret:
      guard let ret = summary.totalReturn else {
        return (String(localized: "Add what you paid to your positions and I'll work out your return."), .portfolio)
      }
      return (String(localized: "You're \(ret.formatted(signed)) overall: \(summary.unrealizedGain >= 0 ? "+" : "")\(format(summary.unrealizedGain)) on the \(format(summary.costBasis)) you put in."), .portfolio)
    }
  }

  // MARK: Context for the model

  /// Everything about the user Dippy's model may use, in plain lines. It stays on the device.
  var context: String {
    var lines: [String] = []
    if summary.hasPositions {
      lines.append("Portfolio: \(format(summary.totalValue)), today \(summary.dayChange.formatted(signed)) (\(format(summary.dayChangeAmount))), \(summary.positions.count) positions.")
      if let ret = summary.totalReturn { lines.append("Total return \(ret.formatted(signed)) on \(format(summary.costBasis)) paid.") }
      lines.append("Dividends \(format(summary.annualDividendIncome)) a year, yield \(summary.dividendYield.formatted(percent)).")
    } else {
      lines.append("The user hasn't entered any shares they own yet.")
    }
    for holding in holdings.prefix(15) {
      let quote = summary.quotes[holding.symbol]
      let price = quote.map { $0.formatted($0.price) } ?? "unknown"
      let today = quote.map { $0.change.formatted(signed) } ?? "?"
      let plans = holding.activeAlerts.map { alert in quote.map { alert.summary(for: $0) } ?? alert.kind.title }
      let owned = holding.isOwned ? "owns \(holding.shares.formatted()) shares" : "watching"
      lines.append("\(holding.symbol): \(price), today \(today), \(owned); plans: \(plans.isEmpty ? "none" : plans.joined(separator: "; "))")
    }
    lines.append("Pro: \(isPro ? "yes" : "no"). Daily brief streak: \(streak) days.")
    return lines.joined(separator: "\n")
  }
}
