import ActivityKit
import SwiftUI
import WidgetKit

/// A stock on its way to a zone, on the Lock Screen, in the Dynamic Island, in StandBy, and on Apple Watch.
struct ZoneLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: ZoneActivityAttributes.self) { context in
      ZoneActivityView(attributes: context.attributes, state: context.state)
        .activityBackgroundTint(Glance.navy)
        .activitySystemActionForegroundColor(Glance.buy)
        .widgetURL(URL(string: "dipwise://stock/\(context.attributes.symbol)"))
    } dynamicIsland: { context in
      let tint = context.attributes.isBuy ? Glance.buy : Glance.sell
      return DynamicIsland {
        // Apple's own shape, kept short: what and how much either side of the island, the progress across the bottom.
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
              OwlMark().frame(width: 14, height: 16)
              Text(context.attributes.symbol).font(.caption.weight(.semibold)).foregroundStyle(Glance.secondary)
            }
            Text(context.state.price)
              .font(.headline.monospacedDigit())
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .foregroundStyle(Glance.text)
          .padding(.leading, 6)
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.trailing) {
          VStack(alignment: .trailing, spacing: 1) {
            Text(context.attributes.isBuy ? "Buy zone" : "Sell zone")
              .font(.caption.weight(.semibold))
              .foregroundStyle(Glance.secondary)
            Text(ZoneActivityView.distanceText(context.state))
              .font(.subheadline.weight(.semibold).monospacedDigit())
              .foregroundStyle(tint)
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .padding(.trailing, 6)
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.bottom) {
          ZoneActivityProgress(state: context.state, zone: context.attributes.zone, tint: tint)
            .foregroundStyle(Glance.text)
            .padding(.horizontal, 6)
            .padding(.top, 4)
        }
      } compactLeading: {
        Text(context.attributes.symbol).font(.caption.weight(.bold))
      } compactTrailing: {
        Text(ZoneActivityView.distanceText(context.state))
          .font(.caption.weight(.bold).monospacedDigit())
          .foregroundStyle(tint)
      } minimal: {
        Text(ZoneActivityView.distanceText(context.state))
          .font(.caption2.weight(.bold).monospacedDigit())
          .foregroundStyle(tint)
          .minimumScaleFactor(0.6)
      }
      .widgetURL(URL(string: "dipwise://stock/\(context.attributes.symbol)"))
      .keylineTint(tint)
    }
    .supplementalActivityFamilies([.small, .medium])
  }
}

private struct ZoneActivityView: View {
  var attributes: ZoneActivityAttributes
  var state: ZoneActivityAttributes.ContentState
  @Environment(\.activityFamily) private var family

  static func distanceText(_ state: ZoneActivityAttributes.ContentState) -> String {
    state.distance == 0 ? String(localized: "In zone") : state.distance.formatted(.percent.precision(.fractionLength(1)))
  }

  var body: some View {
    let tint = attributes.isBuy ? Glance.buy : Glance.sell
    Group {
      if family == .small {
        VStack(alignment: .leading, spacing: 4) {
          HStack {
            Text(attributes.symbol).font(.headline)
            Spacer()
            Text(Self.distanceText(state)).font(.headline.monospacedDigit()).foregroundStyle(tint)
          }
          Text(state.price).font(.caption.monospacedDigit())
        }
        .padding(10)
        // StandBy, Apple Watch and CarPlay draw this small one on their own: the widgets' navy, never plain black.
        .background(Glance.navy, in: .rect(cornerRadius: 14))
      } else {
        VStack(alignment: .leading, spacing: 10) {
          HStack(spacing: 10) {
            OwlMark()
              .frame(width: 30, height: 34)
            Text(attributes.symbol).font(.headline)
            Spacer()
            Text(state.price).font(.headline.monospacedDigit())
          }
          ZoneActivityProgress(state: state, zone: attributes.zone, tint: tint)
        }
        .padding(14)
      }
    }
    .foregroundStyle(Glance.text)
    
  }
}

private struct ZoneActivityProgress: View {
  var state: ZoneActivityAttributes.ContentState
  var zone: String
  var tint: Color

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      GeometryReader { geometry in
        Capsule().fill(Glance.tile)
          .overlay(alignment: .leading) {
            Capsule().fill(tint).frame(width: max(8, geometry.size.width * state.progress))
          }
      }
      .frame(height: 8)
      HStack {
        Text(zone).lineLimit(1).minimumScaleFactor(0.7)
        Spacer()
        Text(state.distance == 0 ? String(localized: "In zone") : String(localized: "\(state.distance.formatted(.percent.precision(.fractionLength(1)))) away"))
          .fontWeight(.semibold)
          .foregroundStyle(tint)
      }
      .font(.caption)
    }
  }
}

/// The whole portfolio through the trading day.
struct PortfolioLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: PortfolioActivityAttributes.self) { context in
      PortfolioActivityView(state: context.state)
        .activityBackgroundTint(Glance.navy)
        .activitySystemActionForegroundColor(Glance.buy)
        .widgetURL(URL(string: "dipwise://portfolio"))
    } dynamicIsland: { context in
      let tint = context.state.dayChange >= 0 ? Glance.buy : Glance.sell
      let change = context.state.dayChange.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
      return DynamicIsland {
        // Apple's own shape, kept short so it never towers over the screen: the total and today either side of the
        // island, the Lock Screen's three boxes in one slim row across the bottom.
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
              OwlMark().frame(width: 14, height: 16)
              Text("Portfolio").font(.caption.weight(.semibold)).foregroundStyle(Glance.secondary)
            }
            Text(context.state.value)
              .font(.headline.monospacedDigit())
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .foregroundStyle(Glance.text)
          .padding(.leading, 6)
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.trailing) {
          VStack(alignment: .trailing, spacing: 1) {
            Text(context.state.dayAmount)
              .font(.caption.weight(.semibold).monospacedDigit())
              .foregroundStyle(Glance.secondary)
              .lineLimit(1)
              .minimumScaleFactor(0.7)
            Label(change, systemImage: context.state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
              .font(.subheadline.weight(.semibold).monospacedDigit())
              .labelStyle(.titleOnly)
              .foregroundStyle(tint)
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .padding(.trailing, 6)
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.bottom) {
          PortfolioActivityDetails(state: context.state, isCompact: true)
            .padding(.horizontal, 6)
            .padding(.top, 4)
        }
      } compactLeading: {
        Image(systemName: context.state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
          .foregroundStyle(tint)
      } compactTrailing: {
        Text(change).font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(tint)
          .lineLimit(1).minimumScaleFactor(0.6)
      } minimal: {
        Text(change).font(.caption2.weight(.bold).monospacedDigit()).foregroundStyle(tint).minimumScaleFactor(0.5)
      }
      .widgetURL(URL(string: "dipwise://portfolio"))
      .keylineTint(tint)
    }
    .supplementalActivityFamilies([.small, .medium])
  }
}

