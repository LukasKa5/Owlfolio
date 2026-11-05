import AppIntents

/// "How close is my closest plan?" Answered by Siri, without opening the app.
struct ClosestPlanIntent: AppIntent {
  static let title: LocalizedStringResource = "Closest Plan"
  static let description = IntentDescription("Tells you which of your plans is closest to its zone.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    let statuses = TargetStatus.sorted(targets: TargetSnapshotStore.loadTargets(), quotes: TargetSnapshotStore.loadQuotes())
    guard let first = statuses.first, let distance = first.distance else {
      return .result(dialog: "You don't have any plans yet.")
    }
    if distance == 0 {
      return .result(dialog: "\(first.target.symbol) is in your zone right now.")
    }
    return .result(dialog: "\(first.target.symbol) is \(distance.formatted(.percent.precision(.fractionLength(1)))) from your zone.")
  }
}

/// "Who reports next?" Answered from the earnings Dipwise last loaded.
struct NextEarningsIntent: AppIntent {
  static let title: LocalizedStringResource = "Next Earnings"
  static let description = IntentDescription("Tells you which of your stocks reports earnings next.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    let upcoming = await EarningsStore.shared.histories.compactMap { symbol, history in history.next().map { (symbol, $0) } }
    guard let next = upcoming.min(by: { $0.1.date < $1.1.date }) else {
      return .result(dialog: "No earnings coming up for your stocks.")
    }
    return .result(dialog: "\(next.0) reports on \(next.1.date.formatted(date: .abbreviated, time: .omitted)).")
  }
}

/// "How's my portfolio today?" From the prices Dipwise last saw.
struct PortfolioTodayIntent: AppIntent {
  static let title: LocalizedStringResource = "Portfolio Today"
  static let description = IntentDescription("Tells you your portfolio's value and how it moved today.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    guard let portfolio = WatchPortfolio.make(stocks: TargetSnapshotStore.loadStocks(), quotes: TargetSnapshotStore.loadQuotes(),
                                              currency: TargetSnapshotStore.loadBaseCurrency(), rates: TargetSnapshotStore.loadRates()) else {
      return .result(dialog: "Add the shares you own in Dipwise, and I'll keep track of your portfolio.")
    }
    let change = portfolio.dayChange.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    return .result(dialog: "Your portfolio is worth \(portfolio.formatted(portfolio.value)), \(change) today.")
  }
}

/// "What's moving today?" The stock that moved most among the ones you follow.
struct BiggestMoverIntent: AppIntent {
  static let title: LocalizedStringResource = "Biggest Mover"
  static let description = IntentDescription("Tells you which of your stocks moved the most today.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    let quotes = TargetSnapshotStore.loadQuotes()
    let followed = TargetSnapshotStore.loadStocks().compactMap { quotes[$0.symbol] }
    guard let mover = followed.max(by: { abs($0.change) < abs($1.change) }) else {
      return .result(dialog: "You're not following any stocks yet.")
    }
    let change = mover.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    return .result(dialog: "\(mover.symbol) moved the most, \(change), at \(mover.formatted(mover.price)).")
  }
}

/// "How does the flock feel?" The crowd's mood from the daily check-ins.
struct FlockMoodIntent: AppIntent {
  static let title: LocalizedStringResource = "Flock Mood"
  static let description = IntentDescription("Tells you how bullish Dipwise investors are this week.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    guard let snapshot = FlockSnapshot.load() else {
      return .result(dialog: "Open the Flock in Dipwise once, and I'll tell you how it feels.")
    }
    let bull = snapshot.bullShare.formatted(.percent.precision(.fractionLength(0)))
    return .result(dialog: "\(bull) of the flock is bullish this week.")
  }
}

struct DipwiseShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: ClosestPlanIntent(), phrases: ["What's closest to my zone in \(.applicationName)", "Check my plans in \(.applicationName)"],
                shortTitle: "Closest Plan", systemImageName: "scope")
    AppShortcut(intent: NextEarningsIntent(), phrases: ["Who reports next in \(.applicationName)", "Next earnings in \(.applicationName)"],
                shortTitle: "Next Earnings", systemImageName: "calendar")
    AppShortcut(intent: PortfolioTodayIntent(), phrases: ["How's my portfolio in \(.applicationName)", "How is my portfolio doing in \(.applicationName)", "My portfolio today in \(.applicationName)"],
                shortTitle: "Portfolio Today", systemImageName: "chart.line.uptrend.xyaxis")
    AppShortcut(intent: BiggestMoverIntent(), phrases: ["What's moving in \(.applicationName)", "Biggest mover in \(.applicationName)"],
                shortTitle: "Biggest Mover", systemImageName: "arrow.up.arrow.down")
    AppShortcut(intent: FlockMoodIntent(), phrases: ["How does the flock feel in \(.applicationName)", "Flock mood in \(.applicationName)"],
                shortTitle: "Flock Mood", systemImageName: "person.3.fill")
  }
}
