import Foundation
import SwiftData

/// The user's rights over their data, in one place: merging what two devices added at once, exporting everything,
/// and deleting everything.
@MainActor
enum UserData {
  /// When two devices add the same stock before they've synced, iCloud ends up with two. Keeps one per ticker, the one
  /// with shares, and moves the other's alerts onto it unless it already has that kind.
  static func mergeDuplicates(in context: ModelContext) {
    let holdings = (try? context.fetch(FetchDescriptor<Holding>(sortBy: [SortDescriptor(\.addedAt)]))) ?? []
    var kept: [String: Holding] = [:]
    var changed = false
    for holding in holdings {
      guard let existing = kept[holding.symbol] else {
        kept[holding.symbol] = holding
        continue
      }
      let (keep, drop) = existing.isOwned || !holding.isOwned ? (existing, holding) : (holding, existing)
      for alert in drop.alerts ?? [] where !keep.activeAlerts.contains(where: { $0.kind == alert.kind }) || !alert.isActive {
        alert.holding = keep
      }
      context.delete(drop)
      kept[holding.symbol] = keep
      changed = true
    }
    if changed { try? context.save() }
  }

  /// Everything Dipwise stores about the user, as readable JSON.
  static func export(from context: ModelContext) -> URL? {
    let holdings = (try? context.fetch(FetchDescriptor<Holding>())) ?? []
    let stocks: [[String: Any]] = holdings.map { holding in
      [
        "symbol": holding.symbol,
        "name": holding.name,
        "shares": holding.shares,
        "averageCost": holding.averageCost,
        "added": holding.addedAt.ISO8601Format(),
        "alerts": (holding.alerts ?? []).map { alert in
          [
            "kind": alert.kindRaw,
            "low": alert.targetPrice,
            "high": alert.upperPrice,
            "active": alert.isActive,
            "created": alert.createdAt.ISO8601Format(),
            "triggered": alert.triggeredAt?.ISO8601Format() ?? "",
            "note": alert.note,
            "journal": alert.journalActionRaw ?? "",
          ] as [String: Any]
        },
      ]
    }
    let settings = (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:])
      .filter { JSONSerialization.isValidJSONObject([$0.value]) }
    let account = AccountStore.shared.account.map { ["provider": "\($0.provider)", "name": $0.name ?? "", "email": $0.email ?? ""] } ?? [:]
    let document: [String: Any] = [
      "exported": Date.now.ISO8601Format(),
      "stocks": stocks,
      "account": account,
      "settings": settings,
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys]) else { return nil }
    let url = FileManager.default.temporaryDirectory.appending(path: "Owlfolio Data.json")
    try? data.write(to: url)
    return url
  }

  /// Deletes everything: stocks, plans and alerts on every device through iCloud, what was shared with the Flock,
  /// the account, and every setting. Purchases stay with the Apple Account.
  static func deleteEverything(in context: ModelContext, flock: FlockService) async {
    for holding in (try? context.fetch(FetchDescriptor<Holding>())) ?? [] {
      for alert in holding.alerts ?? [] { await flock.withdraw(alert) }
      context.delete(holding)
    }
    try? context.save()
    await flock.withdrawPortfolio()
    if let account = AccountStore.shared.account, account.provider == .dipwise, let token = account.token {
      try? await DipwiseAccounts.delete(token: token)
    }
    // The server's copy of this device's alerts, so nothing is sent for alerts that no longer exist.
    await PushAlerts.clearServer()
    AccountStore.shared.signOut()
    if let domain = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: domain) }
    UserDefaults(suiteName: AppGroup.id)?.removePersistentDomain(forName: AppGroup.id)
    try? FileManager.default.removeItem(at: LogoFile.folder)
    SnapshotPublisher.publish(context: context)
  }
}
