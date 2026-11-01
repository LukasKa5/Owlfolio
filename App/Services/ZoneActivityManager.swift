#if os(iOS)
import ActivityKit
import Foundation

/// Starts, updates, and ends the Live Activities that follow a stock to a zone. They update whenever Dipwise refreshes
/// prices: while it's open and in the background, as often as iOS allows.
@MainActor
enum ZoneActivityManager {
  private static func state(rule: AlertRule, quote: Quote) -> ZoneActivityAttributes.ContentState {
    ZoneActivityAttributes.ContentState(price: quote.formatted(quote.price), change: quote.change,
                                        progress: rule.progress(for: quote), distance: rule.distance(for: quote) ?? 1)
  }

  static var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

  static func isFollowing(_ symbol: String) -> Bool {
    Activity<ZoneActivityAttributes>.activities.contains { $0.attributes.symbol == symbol }
  }

  static func start(symbol: String, rule: AlertRule, quote: Quote) throws {
    let zone = rule.summary { quote.formatted($0) }
    let attributes = ZoneActivityAttributes(symbol: symbol, zone: zone, isBuy: rule.kind.side == .buy)
    _ = try Activity.request(attributes: attributes, content: .init(state: state(rule: rule, quote: quote), staleDate: .now.addingTimeInterval(3600)))
  }

  static func stop(symbol: String) async {
    for activity in Activity<ZoneActivityAttributes>.activities where activity.attributes.symbol == symbol {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  /// Brings every activity up to date. Reaching the zone ends it, and the last state stays on the Lock Screen a while.
  static func update(holdings: [Holding], quotes: [String: Quote]) async {
    for activity in Activity<ZoneActivityAttributes>.activities {
      let symbol = activity.attributes.symbol
      guard let quote = quotes[symbol], let holding = holdings.first(where: { $0.symbol == symbol }),
            let alert = activity.attributes.isBuy ? holding.buyZone : holding.sellZone else { continue }
      let new = state(rule: alert.rule, quote: quote)
      let content = ActivityContent(state: new, staleDate: .now.addingTimeInterval(3600))
      if new.distance == 0 {
        await activity.end(content, dismissalPolicy: .default)
      } else {
        await activity.update(content)
      }
    }
  }
}

/// The Live Activity that follows the whole portfolio.
@MainActor
enum PortfolioActivityManager {
  static var isFollowing: Bool { !Activity<PortfolioActivityAttributes>.activities.isEmpty }

  private static func state(_ summary: PortfolioSummary, format: (Double) -> String) -> PortfolioActivityAttributes.ContentState {
    let amount = summary.dayChangeAmount
    let top = summary.positions.max { abs($0.quote.change) < abs($1.quote.change) }
    return .init(value: format(summary.totalValue), dayAmount: (amount >= 0 ? "+" : "") + format(amount), dayChange: summary.dayChange,
                 mover: top.map { "\($0.holding.symbol) \($0.quote.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))" },
                 closestPlan: closestPlan(summary), nextEarnings: nextEarnings(summary),
                 updatedAt: .now)
  }

  private static func closestPlan(_ summary: PortfolioSummary) -> String? {
    guard let alert = summary.nearestAlerts.first, let quote = summary.quotes[alert.symbol],
          let distance = alert.distance(for: quote) else { return nil }
    return "\(alert.symbol) \(distance == 0 ? String(localized: "Now") : distance.formatted(.percent.precision(.fractionLength(1))))"
  }

  private static func nextEarnings(_ summary: PortfolioSummary) -> String? {
    let upcoming = summary.holdings.compactMap { holding in
      EarningsStore.shared.histories[holding.symbol]?.next().map { (symbol: holding.symbol, date: $0.date) }
    }
    guard let next = upcoming.min(by: { $0.date < $1.date }) else { return nil }
    return "\(next.symbol) \(next.date.formatted(.dateTime.month(.abbreviated).day()))"
  }

  static func start(_ summary: PortfolioSummary, format: (Double) -> String) throws {
    _ = try Activity.request(attributes: PortfolioActivityAttributes(), content: .init(state: state(summary, format: format), staleDate: .now.addingTimeInterval(3600)))
  }

  static func stop() async {
    for activity in Activity<PortfolioActivityAttributes>.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  static func update(_ summary: PortfolioSummary, format: (Double) -> String) async {
    guard summary.hasPositions else { return }
    let content = ActivityContent(state: state(summary, format: format), staleDate: Date.now.addingTimeInterval(3600))
    for activity in Activity<PortfolioActivityAttributes>.activities {
      await activity.update(content)
    }
  }
}
#endif
