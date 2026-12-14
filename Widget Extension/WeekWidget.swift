import SwiftUI
import WidgetKit

/// Your week: the portfolio over the last five sessions against the S&P 500, the best and worst stock, and the plan
/// closest to happening. On the Home Screen and the Lock Screen, so the weekly look-back is always one glance away.
struct WeekWidget: Widget {
  let kind = "WeekWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: WeekProvider()) { entry in
      WeekWidgetView(entry: entry)
    }
    .configurationDisplayName("Your Week")
    .description("Your week against the S&P 500, your best and worst stock, and the plan closest to happening.")
    .supportedFamilies(WidgetData.families([.systemSmall, .systemMedium], accessories: WidgetData.lockScreen))
  }
}

struct WeekEntry: TimelineEntry {
  var date: Date
  var report: WeekReport?
}

struct WeekProvider: TimelineProvider {
  func placeholder(in context: Context) -> WeekEntry { Self.sample }

  func getSnapshot(in context: Context, completion: @escaping (WeekEntry) -> Void) {
    let report = WeekReport.load()
    completion(report == nil && context.isPreview ? Self.sample : WeekEntry(date: .now, report: report))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<WeekEntry>) -> Void) {
    Task {
      let symbols = TargetSnapshotStore.loadStocks().map(\.symbol) + TargetSnapshotStore.loadTargets().map(\.symbol)
      _ = await WidgetData.quotes(for: symbols)
      completion(Timeline(entries: [WeekEntry(date: .now, report: WeekReport.load())], policy: WidgetData.policy))
    }
  }

  static let sample = WeekEntry(date: .now, report: WeekReport(
    change: 0.021, amount: 2_512, currency: "USD", market: 0.012,
    best: .init(symbol: "NVDA", change: 0.064), worst: .init(symbol: "TSLA", change: -0.031),
    nearest: (symbol: "AAPL", distance: 0.018, isBuy: true)))
}

struct WeekWidgetView: View {
  var entry: WeekEntry
  @Environment(\.widgetFamily) private var family

  private func signed(_ value: Double) -> String {
    value.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
  }

  var body: some View {
    Group {
      if let report = entry.report {
        switch family {
        case .accessoryInline:
          Text("Week \(signed(report.change))\(report.market.map { " · S&P \(signed($0))" } ?? "")")
        case .accessoryRectangular: rectangular(report)
        case .systemMedium: medium(report)
        default: small(report)
        }
      } else {
        VStack(spacing: 6) {
          WidgetOwl(size: 34)
          Text("Add what you own in Owlfolio to see your week here.")
            .font(.caption.weight(.semibold))
            .multilineTextAlignment(.center)
        }
      }
    }
    .foregroundStyle(Glance.text)
    .dipwiseWidgetBackground()
    .widgetURL(URL(string: "dipwise://portfolio"))
  }

  private func rectangular(_ report: WeekReport) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text("Your Week")
        .font(.caption2.weight(.semibold))
        .widgetAccentable()
      Text(signed(report.change))
        .font(.headline.monospacedDigit())
      if let market = report.market {
        Text("S&P 500 \(signed(market))")
          .font(.caption.monospacedDigit())
      }
    }
  }

  /// The week's number big, then you against the market as two bars.
  private func small(_ report: WeekReport) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Your Week")
        .font(.caption.weight(.semibold))
        .foregroundStyle(Glance.secondary)
      Text(signed(report.change))
        .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
        .foregroundStyle(report.change >= 0 ? Glance.buy : Glance.sell)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
      Spacer(minLength: 0)
      race(report)
    }
  }

  private func medium(_ report: WeekReport) -> some View {
    HStack(alignment: .top, spacing: 16) {
      small(report)
      VStack(alignment: .leading, spacing: 8) {
        if let best = report.best { moverRow(title: "Best", mover: best) }
        if let worst = report.worst { moverRow(title: "Worst", mover: worst) }
        Spacer(minLength: 0)
        if let nearest = report.nearest {
          Label {
            Text(nearest.isBuy ? "\(nearest.symbol) \(nearest.distance.formatted(.percent.precision(.fractionLength(1)))) from buy" : "\(nearest.symbol) \(nearest.distance.formatted(.percent.precision(.fractionLength(1)))) from sell")
          } icon: {
            Image(systemName: "scope")
          }
          .font(.caption.weight(.semibold))
          .foregroundStyle(nearest.isBuy ? Glance.buy : Glance.sell)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func moverRow(title: LocalizedStringKey, mover: WeekReport.Mover) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Glance.secondary)
      HStack {
        Text(mover.symbol).font(.subheadline.weight(.bold))
        Spacer()
        Text(signed(mover.change))
          .font(.subheadline.weight(.semibold).monospacedDigit())
          .foregroundStyle(mover.change >= 0 ? Glance.buy : Glance.sell)
      }
    }
  }

  /// You and the S&P 500 as two bars on one scale.
  private func race(_ report: WeekReport) -> some View {
    let values = [report.change, report.market ?? 0]
    let widest = max(values.map(abs).max() ?? 0.01, 0.001)
    return VStack(alignment: .leading, spacing: 4) {
      bar(title: "You", value: report.change, widest: widest, color: report.change >= 0 ? Glance.buy : Glance.sell)
      if let market = report.market {
        bar(title: "S&P", value: market, widest: widest, color: Glance.secondary)
      }
    }
  }

  private func bar(title: LocalizedStringKey, value: Double, widest: Double, color: Color) -> some View {
    HStack(spacing: 6) {
      Text(title)
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Glance.secondary)
        .frame(width: 26, alignment: .leading)
      GeometryReader { geometry in
        Capsule().fill(color)
          .frame(width: max(4, geometry.size.width * abs(value) / widest))
      }
      .frame(height: 6)
    }
  }
}
