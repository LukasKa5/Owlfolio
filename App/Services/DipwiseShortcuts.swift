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

struct DipwiseShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: ClosestPlanIntent(), phrases: ["What's closest to my zone in \(.applicationName)", "Check my plans in \(.applicationName)"],
                shortTitle: "Closest Plan", systemImageName: "scope")
    AppShortcut(intent: NextEarningsIntent(), phrases: ["Who reports next in \(.applicationName)", "Next earnings in \(.applicationName)"],
                shortTitle: "Next Earnings", systemImageName: "calendar")
  }
}
