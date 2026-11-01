import SwiftUI
import WidgetKit
#if os(iOS)
import ActivityKit
import Foundation

/// A Live Activity following one stock on its way to the user's zone.
struct ZoneActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var price: String
    var change: Double
    /// Fraction of the way to the zone, 0 to 1.
    var progress: Double
    /// How far away it is, as a fraction. Zero once it's in the zone.
    var distance: Double
  }

  var symbol: String
  var zone: String
  var isBuy: Bool
}

/// A Live Activity following the whole portfolio through the trading day.
struct PortfolioActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var value: String
    var dayAmount: String
    var dayChange: Double
    /// The position moving most today, like "NVDA +2.1%".
    var mover: String?
    /// The nearest plan, like "AMZN buy zone 3.6%".
    var closestPlan: String?
    /// The next report among the user's stocks, like "NVDA Tue, Nov 3".
    var nextEarnings: String?
    var updatedAt: Date
  }
}

/// The whole portfolio on the Lock Screen: the total, today, and the three things worth a glance, with Dippy on watch.
struct PortfolioActivityView: View {
  var state: PortfolioActivityAttributes.ContentState
  @Environment(\.activityFamily) private var family

  var body: some View {
    let tint = state.dayChange >= 0 ? Brand.buy : Brand.sell
    let change = state.dayChange.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    Group {
      if family == .small {
        VStack(alignment: .leading, spacing: 2) {
          Text(state.value).font(.headline.monospacedDigit()).minimumScaleFactor(0.6).lineLimit(1)
          Text(change).font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(tint)
        }
        .padding(8)
      } else {
        VStack(alignment: .leading, spacing: 8) {
          HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1) {
              Text(state.value).font(.title2.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
              Text("\(change) · \(state.dayAmount) today")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            OwlMark().frame(width: 42, height: 48)
          }
          HStack(alignment: .top, spacing: 8) {
            detail("Biggest move", state.mover)
            detail("Closest plan", state.closestPlan)
            detail("Earnings", state.nextEarnings)
          }
          Text("Prices 15 min delayed · \(state.updatedAt, format: .dateTime.hour().minute())")
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.7))
        }
        .padding(14)
      }
    }
    .foregroundStyle(.white)
    .environment(\.colorScheme, .dark)
  }

  private func detail(_ title: LocalizedStringKey, _ value: String?) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(title).font(.caption2).foregroundStyle(.white.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.8)
      Text(value ?? "–").font(.caption.weight(.semibold).monospacedDigit()).lineLimit(2).minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
#endif
