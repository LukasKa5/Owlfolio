import Foundation
import Observation
import SwiftData

/// Where the user's stocks, plans and alerts live: in the user's private iCloud, automatically, the way Apple's own apps
/// keep notes and reminders. No Owlfolio account is needed, so nothing is lost when the app is deleted and installed
/// again, or when the user moves to a new iPhone, and every iPhone, iPad, Mac and Apple Watch on the same Apple Account
/// shows the same plans. Without iCloud the same store simply stays on the device, and syncs once iCloud is back.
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
    let made = Self.make(synced: synced)
    // If iCloud's store couldn't open, the app runs on the device-only one; say so honestly.
    isSynced = synced && made.configurations.contains { $0.cloudKitContainerIdentifier != nil }
    container = made
  }

  /// Everyone, except tests and demo runs.
  private static var wantsSync: Bool {
    let arguments = ProcessInfo.processInfo.arguments
    let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    if isTesting || arguments.contains("-localStoreOnly") || arguments.contains("-demoPortfolio") { return false }
    #if DEBUG
    if DemoPortfolio.isShowcase { return false }
    #endif
    return FlockConfiguration.containerID != nil
  }

  /// Whether this device is signed in to iCloud right now, for saying where the data is.
  var isICloudAvailable: Bool { isSynced && FileManager.default.ubiquityIdentityToken != nil }

  private static let migratedKey = "store.movedToICloud"

  private static func make(synced: Bool) -> ModelContainer {
    let schema = Schema([Holding.self, PriceAlert.self])
    if synced, let id = FlockConfiguration.containerID,
       let container = try? ModelContainer(for: schema, configurations: ModelConfiguration("Synced", schema: schema, cloudKitDatabase: .private(id))) {
      moveDeviceOnlyData(into: container, schema: schema)
      return container
    }
    #if DEBUG
    // Showcase Mode gets its own file, so the demo portfolio never replaces the real one.
    if DemoPortfolio.isShowcase,
       let container = try? ModelContainer(for: schema, configurations: ModelConfiguration("Showcase", schema: schema, cloudKitDatabase: .none)) {
      return container
    }
    #endif
    // The device-only store keeps the original file name, so data from before sync existed is still there.
    do {
      return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
    } catch {
      fatalError("Could not open the Owlfolio database: \(error)")
    }
  }

  /// Once, the first time the synced store opens: what was kept on this device only, from before Owlfolio synced
  /// without an account, moves into it. The device-only copy is emptied, so it can never come back after being deleted
  /// on another device.
  private static func moveDeviceOnlyData(into container: ModelContainer, schema: Schema) {
    guard !UserDefaults.standard.bool(forKey: migratedKey),
          let local = try? ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
    else { return }
    copy(from: local.mainContext, to: container.mainContext)
    try? local.mainContext.delete(model: Holding.self)
    try? local.mainContext.delete(model: PriceAlert.self)
    try? local.mainContext.save()
    UserDefaults.standard.set(true, forKey: migratedKey)
  }

  /// After signing in: this device's data joins the synced store, then the app switches to it.
  func startSyncing() {
    guard !isSynced, Self.wantsSync else { return }
    let local = container
    let synced = Self.make(synced: true)
    Self.copy(from: local.mainContext, to: synced.mainContext)
    switchTo(synced, synced: true)
  }

  /// Only when iCloud sync can't be used at all: a copy stays on this device.
  func stopSyncing() {
    guard isSynced else { return }
    let synced = container
    let local = Self.make(synced: false)
    Self.copy(from: synced.mainContext, to: local.mainContext)
    switchTo(local, synced: false)
  }

  /// After deleting everything: a fresh start on the same kind of store.
  func resetToLocal() {
    let synced = Self.wantsSync
    switchTo(Self.make(synced: synced), synced: synced)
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
      copy.isWatched = holding.isWatched
      copy.splitsAppliedThrough = holding.splitsAppliedThrough
      copy.purchasesData = holding.purchasesData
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
