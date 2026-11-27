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
    /// The next expected dividend among the user's stocks, like "KO Nov 14".
    var nextDividend: String?
    var updatedAt: Date
  }
}

/// The whole portfolio on the Lock Screen: the total, today, and the three things worth a glance, with Dippy on watch.
struct PortfolioActivityView: View {
  var state: PortfolioActivityAttributes.ContentState
  @Environment(\.activityFamily) private var family

  var body: some View {
    let tint = state.dayChange >= 0 ? Glance.buy : Glance.sell
    let change = state.dayChange.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    Group {
      if family == .small {
        VStack(alignment: .leading, spacing: 2) {
          Text(state.value).font(.headline.monospacedDigit()).minimumScaleFactor(0.6).lineLimit(1)
          Label(change, systemImage: state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
            .font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(tint)
        }
        .padding(8)
      } else {
        VStack(alignment: .leading, spacing: 10) {
          // The total and today, with Dippy, the way the Home hero card shows them.
          HStack(alignment: .center, spacing: 10) {
            OwlMark().frame(width: 34, height: 39)
            // One grid: the small lines side by side on top, the total and today's change side by side under them,
            // so both big numbers sit on exactly the same line.
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 0) {
              GridRow(alignment: .firstTextBaseline) {
                Text("Portfolio · \(state.updatedAt, format: .dateTime.hour().minute())")
                  .font(.caption2.weight(.semibold))
                  .foregroundStyle(Glance.secondary)
                  .lineLimit(1)
                Spacer(minLength: 8).gridCellUnsizedAxes(.vertical)
                Text(state.dayAmount)
                  .font(.caption2.weight(.semibold).monospacedDigit())
                  .foregroundStyle(Glance.secondary)
                  .lineLimit(1)
                  .minimumScaleFactor(0.7)
                  .gridColumnAlignment(.trailing)
              }
              GridRow(alignment: .firstTextBaseline) {
                Text(state.value)
                  .font(.title3.bold().monospacedDigit())
                  .lineLimit(1)
                  .minimumScaleFactor(0.6)
                Spacer(minLength: 8).gridCellUnsizedAxes(.vertical)
                Label(change, systemImage: state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                  .font(.title3.bold().monospacedDigit())
                  .foregroundStyle(tint)
                  .lineLimit(1)
                  .minimumScaleFactor(0.6)
              }
            }
          }
          // Three tiles of the same size, one line each, so nothing ever wraps or crowds on any iPhone.
          PortfolioActivityDetails(state: state)
        }
        .padding(14)
      }
    }
    .foregroundStyle(Glance.text)
  }
}

/// The three things worth a glance, as three boxes of the same size with one line each, so nothing ever wraps or
/// crowds. Shared by the Lock Screen and the Dynamic Island.
struct PortfolioActivityDetails: View {
  var state: PortfolioActivityAttributes.ContentState
  /// Slimmer, for the Dynamic Island, where every point of height counts.
  var isCompact = false

  var body: some View {
    HStack(spacing: 6) {
      tile("arrow.up.arrow.down", "Mover", state.mover)
      tile("scope", "Closest plan", state.closestPlan)
      tile("banknote", "Dividend", state.nextDividend)
    }
  }

  private func tile(_ symbol: String, _ title: LocalizedStringKey, _ value: String?) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Label(title, systemImage: symbol)
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Glance.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
      Text(value ?? "–")
        .font(.caption.weight(.bold).monospacedDigit())
        .foregroundStyle(Glance.text)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .padding(.horizontal, 8)
    .padding(.vertical, isCompact ? 4 : 6)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Glance.tile, in: .rect(cornerRadius: isCompact ? 12 : 10, style: .continuous))
  }
}
#endif
