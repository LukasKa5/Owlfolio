import Foundation

/// A badge earned through good investing habits.
struct Achievement: Identifiable {
  var id: String
  var title: String
  var detail: String
  /// Why this habit matters, shown when the badge is tapped.
  var explanation: String
  var systemImage: String
  var current: Double
  var goal: Double
  var unit: String = ""
  /// Harder levels after the first, each a real stretch. The outfit comes with the first; the rest earn stars.
  var more: [Double] = []

  private var goals: [Double] { [goal] + more }
  /// How many levels are done: 0 until the first goal, up to all of them.
  var level: Int { goals.filter { current >= $0 }.count }
  var levels: Int { goals.count }
  var isMastered: Bool { level == levels }
  private var nextGoal: Double? { goals.first { current < $0 } }

  /// Progress toward the next level, or full once mastered.
  var progress: Double { nextGoal.map { $0 == 0 ? 0 : min(1, current / $0) } ?? 1 }
  var isUnlocked: Bool { current >= goal }

  var progressLabel: String {
    guard let next = nextGoal else { return levels > 1 ? String(localized: "Mastered") : String(localized: "Unlocked") }
    let count = "\(Int(current.rounded(.down))) of \(Int(next))\(unit.isEmpty ? "" : " \(unit)")"
    if level > 0 { return String(localized: "Level \(level + 1): \(count)") }
    if goal == 1 { return String(localized: "Not yet") }
    return count
  }

  /// Every achievement and how close the user is to it.
  @MainActor
  static func all(progress: ProgressStore, holdings: [Holding], quotes: [String: Quote], isPro: Bool = false) -> [Achievement] {
    let alerts = holdings.flatMap { $0.alerts ?? [] }
    let smartKinds = Set(alerts.filter { $0.kind.isSmart }.map(\.kind)).count
    let fullPlans = holdings.filter { $0.buyZone != nil && $0.sellZone != nil }.count
    let caughtDips = alerts.filter { $0.kind.side == .buy && $0.triggeredAt != nil }.count
    let oldestActiveDays = alerts.filter(\.isActive).map { Date.now.timeIntervalSince($0.createdAt) / 86_400 }.max() ?? 0
    let dividendStocks = holdings.filter { $0.isOwned && (quotes[$0.symbol]?.trailingAnnualDividend ?? 0) > 0 }.count

    return [
      Achievement(id: "first-plan", title: String(localized: "First Plan"), detail: String(localized: "Set your first alert."),
                  explanation: String(localized: "Every good investment starts with a plan. Deciding your price before the market moves keeps emotions out of it."),
                  systemImage: "scope", current: Double(progress.alertsCreated), goal: 1, unit: "alerts", more: [10, 50]),
      Achievement(id: "full-plan", title: String(localized: "Full Plan"), detail: String(localized: "Set a buy zone and a sell zone on the same stock."),
                  explanation: String(localized: "Knowing where you'd buy more and where you'd take profit turns a hunch into a complete plan."),
                  systemImage: "arrow.up.and.down", current: Double(fullPlans), goal: 1, unit: "stocks", more: [3, 10]),
      Achievement(id: "toolkit", title: String(localized: "Smart Toolkit"), detail: String(localized: "Use three different kinds of smart alerts."),
                  explanation: String(localized: "Trend, momentum, and position alerts each catch different moments. Using several means fewer surprises."),
                  systemImage: "sparkles", current: Double(smartKinds), goal: 3, unit: "kinds", more: [6, 12]),
      Achievement(id: "diversified", title: String(localized: "Diversified"), detail: String(localized: "Watch five different stocks."),
                  explanation: String(localized: "Spreading attention across several companies means one bad day doesn't define your portfolio."),
                  systemImage: "square.grid.2x2.fill", current: Double(holdings.count), goal: 5, unit: "stocks", more: [10, 20]),
      Achievement(id: "dip-catcher", title: String(localized: "Dip Catcher"), detail: String(localized: "Have one of your buy alerts fire."),
                  explanation: String(localized: "Your patience paid off: the price came to you instead of you chasing it."),
                  systemImage: "checkmark.seal.fill", current: Double(caughtDips), goal: 1, unit: "dips", more: [5, 15]),
      Achievement(id: "patient", title: String(localized: "Patient Owl"), detail: String(localized: "Keep an alert waiting for 30 days."),
                  explanation: String(localized: "The best prices rarely arrive on schedule. Letting a plan wait is a superpower most investors lack."),
                  systemImage: "hourglass", current: oldestActiveDays, goal: 30, unit: "days", more: [90, 180]),
      Achievement(id: "streak-30", title: String(localized: "Unstoppable"), detail: String(localized: "Reach a 30-day streak."),
                  explanation: String(localized: "A month of daily check-ins. You're investing with routine, not emotion."),
                  systemImage: "bolt.fill", current: Double(progress.longestStreak), goal: 30, unit: "days", more: [100, 365]),
      Achievement(id: "flock-voice", title: String(localized: "Flock Voice"), detail: String(localized: "Vote on 10 stocks with the flock."),
                  explanation: String(localized: "Your votes make the crowd's mood more accurate for everyone, including you."),
                  systemImage: "person.3.fill", current: Double(progress.votes), goal: 10, unit: "votes", more: [50, 200]),
      // Kept under its old ID, so the outfit it earned stays earned.
      Achievement(id: "journal", title: String(localized: "On a Roll"), detail: String(localized: "Reach a 7-day streak."),
                  explanation: String(localized: "A full week of one-minute check-ins. Habits like this are what keep investors calm when markets aren't."),
                  systemImage: "flame.fill", current: Double(progress.longestStreak), goal: 7, unit: "days", more: [14, 21]),
      Achievement(id: "income", title: String(localized: "Income Seeker"), detail: String(localized: "Own a stock that pays dividends."),
                  explanation: String(localized: "Dividends pay you to wait. Reinvested, they've historically made up a big part of long-term returns."),
                  systemImage: "leaf.fill", current: Double(dividendStocks), goal: 1, unit: "stocks", more: [3, 8]),
      Achievement(id: "wise", title: String(localized: "Wise Owl"), detail: String(localized: "Do 50 daily briefs."),
                  explanation: String(localized: "Fifty mornings of checking your plan calmly. That's how good investors are made. Dippy is proud."),
                  systemImage: "graduationcap.fill", current: Double(progress.briefs), goal: 50, unit: "briefs", more: [150, 365]),
      // Last of all: Pro's winter outfit. Wearing it lets it snow softly across the whole app.
      Achievement(id: "winter", title: String(localized: "Winter Dippy"), detail: String(localized: "Comes with Owlfolio Pro."),
                  explanation: String(localized: "Dippy puts on his Christmas hat, and your portfolio card on Home becomes a winter night: snow falls and settles on your chart, and now and then Santa flies past. Take the hat off to end it."),
                  systemImage: "snowflake", current: isPro ? 1 : 0, goal: 1),
    ]
  }
}
