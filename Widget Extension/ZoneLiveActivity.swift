#if os(iOS)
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
        // Apple's own shape: what and where on the left, how far on the right, the way there across the bottom.
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 0) {
            Text(context.attributes.symbol)
              .font(.caption.weight(.semibold))
              .foregroundStyle(Glance.secondary)
            Text(context.state.price)
              .font(.title3.weight(.semibold).monospacedDigit())
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .foregroundStyle(Glance.text)
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.trailing) {
          VStack(alignment: .trailing, spacing: 0) {
            Text(context.attributes.isBuy ? "To buy zone" : "To sell zone")
              .font(.caption.weight(.semibold))
              .foregroundStyle(Glance.secondary)
            Text(ZoneActivityView.distanceText(context.state))
              .font(.title3.weight(.semibold).monospacedDigit())
              .foregroundStyle(tint)
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.bottom) {
          // Dippy sits here, in the flat part of the island, where the rounded corners can't clip him.
          HStack(spacing: 10) {
            OwlMark().frame(width: 26, height: 30)
            VStack(alignment: .leading, spacing: 6) {
              ZoneActivityBar(progress: context.state.progress, tint: tint)
              Text(context.attributes.zone)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(Glance.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
          }
          .padding(.top, 4)
        }
      } compactLeading: {
        // One thing, split across the island: how far along, as a ring, and how far is left.
        ZoneActivityRing(progress: context.state.progress, tint: tint)
          .frame(width: 18, height: 18)
      } compactTrailing: {
        if context.state.distance == 0 {
          Image(systemName: "checkmark")
            .font(.caption.weight(.bold))
            .foregroundStyle(tint)
            .accessibilityLabel("In zone")
        } else {
          CompactPercent(value: context.state.distance, signed: false, tint: tint)
        }
      } minimal: {
        // The smallest place, like the circle on iPhone Duo's side bar: just the ring, never cut-off text.
        ZoneActivityRing(progress: context.state.progress, tint: tint)
          .frame(width: 18, height: 18)
      }
      .widgetURL(URL(string: "dipwise://stock/\(context.attributes.symbol)"))
      .keylineTint(tint)
      .contentMargins(.horizontal, 18, for: .expanded)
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
        HStack(spacing: 8) {
          ZoneActivityRing(progress: state.progress, tint: tint)
            .frame(width: 24, height: 24)
          VStack(alignment: .leading, spacing: 0) {
            Text(attributes.symbol).font(.headline)
            Text(Self.distanceText(state)).font(.caption.bold().monospacedDigit()).foregroundStyle(tint)
          }
          Spacer(minLength: 0)
        }
        .padding(10)
        // StandBy, Apple Watch and CarPlay draw this small one on their own: the widgets' navy, never plain black.
        .background(Glance.navy, in: .rect(cornerRadius: 14))
      } else {
        // The Lock Screen: the stock and its zone on the left, the price and how far on the right, the way there below.
        // One grid, so each left line and its right partner share a baseline.
        VStack(alignment: .leading, spacing: 12) {
          HStack(alignment: .center, spacing: 10) {
            OwlMark().frame(width: 30, height: 34)
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
              GridRow(alignment: .firstTextBaseline) {
                Text(attributes.symbol)
                  .font(.title3.bold())
                  .lineLimit(1)
                Spacer(minLength: 8).gridCellUnsizedAxes(.vertical)
                Text(state.price)
                  .font(.title3.bold().monospacedDigit())
                  .lineLimit(1)
                  .minimumScaleFactor(0.6)
                  .gridColumnAlignment(.trailing)
              }
              GridRow(alignment: .firstTextBaseline) {
                Text(attributes.isBuy ? "Buy zone \(attributes.zone)" : "Sell zone \(attributes.zone)")
                  .font(.caption.weight(.semibold).monospacedDigit())
                  .foregroundStyle(Glance.secondary)
                  .lineLimit(1)
                  .minimumScaleFactor(0.7)
                Spacer(minLength: 8).gridCellUnsizedAxes(.vertical)
                Label(state.distance == 0 ? String(localized: "In zone") : String(localized: "\(state.distance.formatted(.percent.precision(.fractionLength(1)))) away"),
                      systemImage: state.distance == 0 ? "checkmark.circle.fill" : (attributes.isBuy ? "arrow.down.right" : "arrow.up.right"))
                  .font(.caption.weight(.bold).monospacedDigit())
                  .foregroundStyle(tint)
                  .lineLimit(1)
              }
            }
          }
          ZoneActivityBar(progress: state.progress, tint: tint)
        }
        .padding(16)
      }
    }
    .foregroundStyle(Glance.text)
  }
}

/// How far along the way to the zone, as a bar.
private struct ZoneActivityBar: View {
  var progress: Double
  var tint: Color

  var body: some View {
    GeometryReader { geometry in
      Capsule().fill(Glance.track)
        .overlay(alignment: .leading) {
          Capsule().fill(tint).frame(width: max(8, geometry.size.width * min(max(progress, 0), 1)))
        }
    }
    .frame(height: 8)
    .accessibilityHidden(true)
  }
}

/// How far along the way to the zone, as a ring, for the island's small spots.
private struct ZoneActivityRing: View {
  var progress: Double
  var tint: Color

  var body: some View {
    ZStack {
      Circle().stroke(Glance.track, lineWidth: 3)
      Circle()
        .trim(from: 0, to: max(0.04, min(progress, 1)))
        .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }
    .padding(1.5)
    .accessibilityHidden(true)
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
            Text("Portfolio").font(.caption.weight(.semibold)).foregroundStyle(Glance.secondary)
            Text(context.state.value)
              .font(.title3.weight(.semibold).monospacedDigit())
              .lineLimit(1)
              .minimumScaleFactor(0.6)
          }
          .foregroundStyle(Glance.text)
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.trailing) {
          VStack(alignment: .trailing, spacing: 1) {
            // The same two lines and sizes as the left side, so both numbers sit on one line.
            Text(context.state.dayAmount)
              .font(.caption.weight(.semibold).monospacedDigit())
              .foregroundStyle(Glance.secondary)
              .lineLimit(1)
              .minimumScaleFactor(0.7)
            HStack(spacing: 3) {
              // The arrow says which way, so the color is never the only cue.
              Image(systemName: context.state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.caption.weight(.bold))
              Text(change)
            }
            .font(.title3.weight(.semibold).monospacedDigit())
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityElement(children: .combine)
          }
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack(alignment: .center, spacing: 10) {
            OwlMark().frame(width: 26, height: 30)
            PortfolioActivityDetails(state: context.state, isCompact: true)
          }
          .padding(.top, 4)
        }
      } compactLeading: {
        OwlMark().frame(width: 16, height: 18)
      } compactTrailing: {
        CompactPercent(value: context.state.dayChange, signed: true, tint: tint)
      } minimal: {
        // The smallest place, like the circle on iPhone Duo's side bar: which way today went, never cut-off text.
        Image(systemName: context.state.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
          .font(.caption.weight(.bold))
          .foregroundStyle(tint)
          .accessibilityLabel(change)
      }
      .widgetURL(URL(string: "dipwise://portfolio"))
      .keylineTint(tint)
      .contentMargins(.horizontal, 18, for: .expanded)
    }
    .supplementalActivityFamilies([.small, .medium])
  }
}


/// A percentage for the island's compact spot that never shrinks out of sight: in full where there's room, without
/// its decimal where there's less, and on iPhone Duo's narrow side bar, the number above its percent sign.
private struct CompactPercent: View {
  var value: Double
  var signed: Bool
  var tint: Color

  var body: some View {
    let style = FloatingPointFormatStyle<Double>.Percent.percent.sign(strategy: signed ? .always() : .automatic)
    let whole = (value * 100).rounded()
    ViewThatFits(in: .horizontal) {
      Text(value.formatted(style.precision(.fractionLength(1))))
      Text(value.formatted(style.precision(.fractionLength(0))))
      VStack(spacing: -2) {
        Text(whole.formatted(.number.precision(.fractionLength(0)).sign(strategy: signed ? .always() : .automatic)))
        Text(verbatim: "%").font(.caption2.weight(.bold))
      }
    }
    .font(.caption.weight(.bold).monospacedDigit())
    .foregroundStyle(tint)
    .lineLimit(1)
  }
}
#endif
