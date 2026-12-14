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
        "purchases": holding.purchases.map { ["date": $0.date.ISO8601Format(), "shares": $0.shares, "price": $0.price, "type": $0.kind.rawValue, "fee": $0.fee] as [String: Any] },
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
  ///
  /// Everything on the device goes at once and the intro opens straight away. Taking back what's on servers (the
  /// Flock, the account, the alert server) carries on in the background, from what's read here first, so a slow or
  /// missing connection never leaves someone waiting on a half-deleted app.
  static func deleteEverything(in context: ModelContext, flock: FlockService) {
    let holdings = (try? context.fetch(FetchDescriptor<Holding>())) ?? []
    let recordNames = holdings.flatMap { $0.alerts ?? [] }.compactMap(\.flockRecordName)
    let installID = FlockConfiguration.installID
    let accountToken = AccountStore.shared.account.flatMap { $0.provider == .dipwise ? $0.token : nil }
    let clearServer = PushAlerts.clearServerRequest()

    for holding in holdings { context.delete(holding) }
    try? context.save()
    AccountStore.shared.signOut()
    // Key by key, so every screen reading a setting sees it go back to its default now, not after a relaunch.
    let defaults = UserDefaults.standard
    if let domain = Bundle.main.bundleIdentifier {
      for key in (defaults.persistentDomain(forName: domain) ?? [:]).keys { defaults.removeObject(forKey: key) }
      defaults.removePersistentDomain(forName: domain)
    }
    UserDefaults(suiteName: AppGroup.id)?.removePersistentDomain(forName: AppGroup.id)
    try? FileManager.default.removeItem(at: LogoFile.folder)
    SnapshotPublisher.publish(context: context)
    Router.shared.reset()
    defaults.set(false, forKey: "hasCompletedOnboarding")

    Task {
      await flock.withdrawEverything(recordNames: recordNames, installID: installID)
      if let accountToken { try? await DipwiseAccounts.delete(token: accountToken) }
      if let clearServer { _ = try? await URLSession.shared.data(for: clearServer) }
    }
  }

}
