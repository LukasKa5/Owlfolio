import Foundation
import Observation
import SwiftData

/// Where the user's stocks, plans and alerts live, following one simple rule:
/// - Not signed in: on this device only.
/// - Signed in: in the user's private iCloud, so every iPhone, iPad, Mac and Apple Watch with that account shows the
///   same Dipwise. Signing in brings this device's data along; signing out keeps a copy here.
@MainActor
@Observable
final class DataStore {
  static let shared = DataStore()

  private(set) var container: ModelContainer
  /// Changes whenever the container does, so the app's views start fresh on the new one.
  private(set) var generation = 0
  private(set) var isSynced: Bool

  private init() {
    let synced = Self.wantsSync
    isSynced = synced
    container = Self.make(synced: synced)
  }

  /// Signed in, and not a test or a demo run.
  private static var wantsSync: Bool {
    let arguments = ProcessInfo.processInfo.arguments
    let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    if isTesting || arguments.contains("-localStoreOnly") || arguments.contains("-demoPortfolio") { return false }
    return AccountStore.shared.account != nil && FlockConfiguration.containerID != nil
  }

  private static func make(synced: Bool) -> ModelContainer {
    let schema = Schema([Holding.self, PriceAlert.self])
    if synced, let id = FlockConfiguration.containerID,
       let container = try? ModelContainer(for: schema, configurations: ModelConfiguration("Synced", schema: schema, cloudKitDatabase: .private(id))) {
      return container
    }
    // The device-only store keeps the original file name, so data from before sync existed is still there.
    do {
      return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
    } catch {
      fatalError("Could not open the Owlfolio database: \(error)")
    }
  }

  /// After signing in: this device's data joins the synced store, then the app switches to it.
  func startSyncing() {
    guard !isSynced, Self.wantsSync else { return }
    let local = container
    let synced = Self.make(synced: true)
    Self.copy(from: local.mainContext, to: synced.mainContext)
    switchTo(synced, synced: true)
  }

  /// After signing out: a copy stays on this device, and the synced data stays safe in iCloud for next time.
  func stopSyncing() {
    guard isSynced else { return }
    let synced = container
    let local = Self.make(synced: false)
    Self.copy(from: synced.mainContext, to: local.mainContext)
    switchTo(local, synced: false)
  }

  /// After deleting everything: an empty device-only store.
  func resetToLocal() {
    switchTo(Self.make(synced: false), synced: false)
  }

  private func switchTo(_ container: ModelContainer, synced: Bool) {
    self.container = container
    isSynced = synced
    generation += 1
    SnapshotPublisher.publish(context: container.mainContext)
  }

  /// Copies every stock and its alerts that the destination doesn't have yet, matched by ticker.
  private static func copy(from source: ModelContext, to destination: ModelContext) {
    let existing = Set(((try? destination.fetch(FetchDescriptor<Holding>())) ?? []).map(\.symbol))
    for holding in (try? source.fetch(FetchDescriptor<Holding>())) ?? [] where !existing.contains(holding.symbol) {
      let copy = Holding(symbol: holding.symbol, name: holding.name, shares: holding.shares, averageCost: holding.averageCost)
      copy.addedAt = holding.addedAt
      destination.insert(copy)
      for alert in holding.alerts ?? [] {
        let new = PriceAlert(rule: alert.rule, priceAtCreation: alert.priceAtCreation, note: alert.note)
        new.id = alert.id
        new.budget = alert.budget
        new.createdAt = alert.createdAt
        new.isActive = alert.isActive
        new.repeats = alert.repeats
        new.expiresAt = alert.expiresAt
        new.conditionMet = alert.conditionMet
        new.triggerCount = alert.triggerCount
        new.triggeredAt = alert.triggeredAt
        new.triggeredPrice = alert.triggeredPrice
        new.seenAt = alert.seenAt
        new.headsUpSentAt = alert.headsUpSentAt
        new.flockRecordName = alert.flockRecordName
        new.peakPrice = alert.peakPrice
        new.journalActionRaw = alert.journalActionRaw
        new.journalPrice = alert.journalPrice
        new.journalDate = alert.journalDate
        new.holding = copy
        destination.insert(new)
      }
    }
    try? destination.save()
  }
}
