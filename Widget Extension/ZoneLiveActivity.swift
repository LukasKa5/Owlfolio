import ActivityKit
import SwiftUI
import WidgetKit

/// A stock on its way to a zone, on the Lock Screen, in the Dynamic Island, in StandBy, and on Apple Watch.
struct ZoneLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: ZoneActivityAttributes.self) { context in
      ZoneActivityView(attributes: context.attributes, state: context.state)
        .activityBackgroundTint(Brand.nightMiddle)
        .activitySystemActionForegroundColor(Brand.mint)
        .widgetURL(URL(string: "dipwise://stock/\(context.attributes.symbol)"))
    } dynamicIsland: { context in
      let tint = context.attributes.isBuy ? Brand.buy : Brand.sell
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Text(context.attributes.symbol).font(.headline)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(context.state.price).font(.headline.monospacedDigit())
        }
        DynamicIslandExpandedRegion(.bottom) {
          ZoneActivityProgress(state: context.state, zone: context.attributes.zone, tint: tint)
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
    let tint = attributes.isBuy ? Brand.buy : Brand.sell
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
        .padding(8)
      } else {
        VStack(alignment: .leading, spacing: 10) {
          HStack(spacing: 10) {
            OwlMark()
              .frame(width: 30, height: 34)
            Text(attributes.symbol).font(.headline)
            Spacer()
            Text(state.price).font(.title3.bold().monospacedDigit())
          }
          ZoneActivityProgress(state: state, zone: attributes.zone, tint: tint)
        }
        .padding(14)
      }
    }
    .foregroundStyle(.white)
    .environment(\.colorScheme, .dark)
  }
}

private struct ZoneActivityProgress: View {
  var state: ZoneActivityAttributes.ContentState
  var zone: String
  var tint: Color

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      GeometryReader { geometry in
        Capsule().fill(.white.opacity(0.15))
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
        .activityBackgroundTint(Brand.nightMiddle)
        .activitySystemActionForegroundColor(Brand.mint)
        .widgetURL(URL(string: "dipwise://portfolio"))
    } dynamicIsland: { context in
      let tint = context.state.dayChange >= 0 ? Brand.buy : Brand.sell
      let change = context.state.dayChange.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Text("Portfolio").font(.subheadline.weight(.semibold))
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(change).font(.headline.monospacedDigit()).foregroundStyle(tint)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack(alignment: .firstTextBaseline) {
            Text(context.state.value).font(.title2.bold().monospacedDigit())
            Spacer()
            Text(context.state.dayAmount).font(.subheadline.monospacedDigit()).foregroundStyle(tint)
          }
        }
      } compactLeading: {
        Image(systemName: context.state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
          .foregroundStyle(tint)
      } compactTrailing: {
        Text(change).font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(tint)
      } minimal: {
        Text(change).font(.caption2.weight(.bold).monospacedDigit()).foregroundStyle(tint).minimumScaleFactor(0.5)
      }
      .widgetURL(URL(string: "dipwise://portfolio"))
      .keylineTint(tint)
    }
    .supplementalActivityFamilies([.small, .medium])
  }
}

private struct PortfolioActivityView: View {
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
          HStack(spacing: 10) {
            OwlMark().frame(width: 30, height: 34)
            Text("Portfolio").font(.headline)
            Spacer()
            Text(change).font(.headline.monospacedDigit()).foregroundStyle(tint)
          }
          HStack(alignment: .firstTextBaseline) {
            Text(state.value).font(.title.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
            Spacer()
            Text(state.dayAmount).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
          }
          HStack {
            if let mover = state.mover { Text(mover) }
            Spacer()
            Text("Prices 15 min delayed · \(state.updatedAt, format: .dateTime.hour().minute())")
          }
          .font(.caption)
          .foregroundStyle(.white.opacity(0.8))
        }
        .padding(14)
      }
    }
    .foregroundStyle(.white)
    .environment(\.colorScheme, .dark)
  }
}
