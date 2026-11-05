import Foundation
import SwiftData
import WidgetKit

/// Shares the active alerts with the widgets and Apple Watch.
@MainActor
enum SnapshotPublisher {
  private static var lastSignature = ""

  static func publish(context: ModelContext) {
    let alerts = (try? context.fetch(FetchDescriptor<PriceAlert>(predicate: #Predicate { $0.isActive }))) ?? []
    let targets = alerts.filter { $0.holding != nil }.map(\.watchedTarget)
    let holdings = (try? context.fetch(FetchDescriptor<Holding>(sortBy: [SortDescriptor(\.addedAt)]))) ?? []
    let stocks = holdings.map { WatchedStock(symbol: $0.symbol, name: $0.name, shares: $0.shares, averageCost: $0.averageCost) }
    // Skip all of it when nothing changed: reloading every widget and messaging the watch each minute made the
    // app stutter on every refresh.
    let signature = "\((try? JSONEncoder().encode(targets))?.base64EncodedString() ?? "")|\((try? JSONEncoder().encode(stocks))?.base64EncodedString() ?? "")|\(AlertSettings.baseCurrency)"
    guard signature != lastSignature else { return }
    lastSignature = signature
    TargetSnapshotStore.save(targets: targets)
    TargetSnapshotStore.save(stocks: stocks)
    TargetSnapshotStore.save(baseCurrency: AlertSettings.baseCurrency)
    WidgetCenter.shared.reloadAllTimelines()
    PushAlerts.sync(targets: targets, quotes: TargetSnapshotStore.loadQuotes())
    #if os(iOS)
    WatchSync.shared.send(targets: targets, stocks: stocks, baseCurrency: AlertSettings.baseCurrency, progress: ProgressSnapshot.load())
    #endif
  }
}
