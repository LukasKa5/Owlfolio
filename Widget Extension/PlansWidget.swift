import AppIntents
import SwiftUI
import WidgetKit

/// The alerts closest to triggering, across all stocks.
struct PlansWidget: Widget {
  let kind = "NearTargetsWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: PlansProvider()) { entry in
      PlansWidgetView(entry: entry)
    }
    .configurationDisplayName("Your Plans")
    .description("Every buy and sell zone, closest first, with the zone and today's price spelled out.")
    .supportedFamilies(WidgetData.families([.systemSmall, .systemMedium, .systemLarge], extraLarge: true,
                                           accessories: WidgetData.lockScreenWithCircle))
  }
}

struct PlansEntry: TimelineEntry {
  var date: Date
  var statuses: [TargetStatus]
  var index: Int = 0
}

struct PlansProvider: TimelineProvider {
  func placeholder(in context: Context) -> PlansEntry {
    PlansEntry(date: .now, statuses: Self.sample)
  }

  func getSnapshot(in context: Context, completion: @escaping (PlansEntry) -> Void) {
    let statuses = TargetStatus.sorted(targets: TargetSnapshotStore.loadTargets(), quotes: TargetSnapshotStore.loadQuotes())
    completion(PlansEntry(date: .now, statuses: statuses.isEmpty && context.isPreview ? Self.sample : statuses, index: WidgetState.planIndex))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PlansEntry>) -> Void) {
    Task {
      let targets = TargetSnapshotStore.loadTargets()
      let quotes = await WidgetData.quotes(for: targets.map(\.symbol))
      let statuses = TargetStatus.sorted(targets: targets, quotes: quotes)
      // The small widget moves on to the next plan every few minutes by itself, and the bigger ones turn the page.
      let start = WidgetState.planIndex
      let entries = WidgetData.rotationDates().enumerated().map { step, date in
        PlansEntry(date: date, statuses: statuses, index: start + step)
      }
      completion(Timeline(entries: entries, policy: WidgetData.policy))
    }
  }

  static let sample: [TargetStatus] = [
    TargetStatus(
      target: WatchedTarget(id: UUID(), symbol: "NVDA", name: "NVIDIA", rule: AlertRule(kind: .buyZone, lower: 170, upper: 178)),
      quote: Quote(symbol: "NVDA", name: "NVIDIA", currency: "USD", price: 182.4, previousClose: 185.2, closes: [], updatedAt: .now)
    ),
    TargetStatus(
      target: WatchedTarget(id: UUID(), symbol: "AAPL", name: "Apple", rule: AlertRule(kind: .sellZone, lower: 255, upper: 265)),
      quote: Quote(symbol: "AAPL", name: "Apple", currency: "USD", price: 247.3, previousClose: 243, closes: [], updatedAt: .now)
    ),
    TargetStatus(
      target: WatchedTarget(id: UUID(), symbol: "MSFT", name: "Microsoft", rule: AlertRule(kind: .rsiOversold, level: 30)),
      quote: Quote(symbol: "MSFT", name: "Microsoft", currency: "USD", price: 512.3, previousClose: 508, closes: [], updatedAt: .now)
    ),
  ]
}

struct PlansWidgetView: View {
  var entry: PlansEntry
  /// Lets the app preview a specific size.
  var previewFamily: WidgetFamily?
  @Environment(\.widgetFamily) private var environmentFamily
  private var family: WidgetFamily { previewFamily ?? environmentFamily }

  private var isPreview: Bool { previewFamily != nil }

  private var current: TargetStatus? {
    entry.statuses.isEmpty ? nil : entry.statuses[entry.index % entry.statuses.count]
  }

  var body: some View {
    Group {
      switch family {
      case .accessoryRectangular: rectangular
      case .accessoryCircular: circular
      case .accessoryInline: inline
      case .systemMedium: list(perPage: 3, columns: 1, detailed: false)
      case .systemLarge: list(perPage: 4, columns: 1, detailed: true)
      case .systemExtraLarge: list(perPage: 6, columns: 2, detailed: true)
      default:
        if family.isExtraLargePortrait { list(perPage: 7, columns: 1, detailed: true) } else { small }
      }
    }
    .foregroundStyle(Glance.text)
    .dipwiseWidgetBackground()
    .widgetURL(current.map { URL(string: "dipwise://stock/\($0.target.symbol)")! } ?? URL(string: "dipwise://alerts"))
  }

  // MARK: Small

  /// One plan, said as a sentence: "4.2% to your buy zone", and where the price is now.
  @ViewBuilder
  private var small: some View {
    if let status = current {
      let color = status.target.rule.kind.side.brandColor
      VStack(alignment: .leading, spacing: 0) {
        WidgetHeader(isPreview: isPreview) {
          HStack(spacing: 6) {
            WidgetBadge(symbol: status.target.symbol, size: 22)
            Text(status.target.symbol)
              .font(.subheadline.bold())
              .lineLimit(1)
              .minimumScaleFactor(0.5)
          }
        } accessory: {
          EmptyView()
        }
        Spacer(minLength: 2)
        Text(status.distance == 0 ? String(localized: "In zone") : distanceText(status.distance))
          .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
          .foregroundStyle(status.distance == 0 ? color : Glance.text)
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .contentTransition(.numericText(value: status.distance ?? 0))
        Group {
          if status.distance == 0 { Text(verbatim: compactSummary(status)) } else { Text(zoneLabel(status)) }
        }
          .font(.caption.weight(.semibold))
          .foregroundStyle(color)
          .lineLimit(1)
          .minimumScaleFactor(0.5)
        Spacer(minLength: 8)
        if let quote = status.quote {
          Text("Now \(compactPrice(quote.price, currency: quote.currency))")
            .font(.caption.monospacedDigit())
            .foregroundStyle(Glance.secondary)
            .lineLimit(1)
            .contentTransition(.numericText(value: quote.price))
        }
        if entry.statuses.count > 1 {
          WidgetPageDots(count: entry.statuses.count, index: entry.index)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
      }
      .id(status.id)
      .transition(.push(from: .trailing))
      .accessibilityElement(children: .combine)
    } else {
      empty
    }
  }

  /// Whole phrases per side, so each language can word them naturally.
  private func zoneLabel(_ status: TargetStatus) -> LocalizedStringKey {
    let isSell = status.target.rule.kind.side == .sell
    return isSell ? "to your sell zone" : "to your buy zone"
  }

  // MARK: Lists

  /// Pages through every plan, a few at a time, closest first; the timeline turns the page every few minutes.
  /// Detailed rows add today's price, where there's room for it.
  @ViewBuilder
  private func list(perPage: Int, columns: Int, detailed: Bool) -> some View {
    if entry.statuses.isEmpty {
      empty
    } else {
      let pages = max(1, (entry.statuses.count + perPage - 1) / perPage)
      let page = entry.index % pages
      let rows = Array(entry.statuses.dropFirst(page * perPage).prefix(perPage))
      let spacing: CGFloat = detailed ? 8 : 5
      VStack(alignment: .leading, spacing: 0) {
        WidgetHeader("Your Plans", isPreview: isPreview) {
          if pages > 1 {
            WidgetPageDots(count: pages, index: page)
          }
        }
        .padding(.bottom, detailed ? 10 : 6)
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
          ForEach(0..<Int((Double(perPage) / Double(columns)).rounded(.up)), id: \.self) { line in
            GridRow {
              ForEach(0..<columns, id: \.self) { column in
                let index = line * columns + column
                if index < rows.count {
                  let status = rows[index]
                  Link(destination: URL(string: "dipwise://stock/\(status.target.symbol)")!) {
                    if detailed { detailedRow(status) } else { compactRow(status) }
                  }
                } else {
                  // Empty slots keep every row the same height, on the last page and with only a few plans.
                  Color.clear
                }
              }
            }
            .frame(maxHeight: detailed ? 86 : .infinity)
          }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .id(page)
        .transition(.push(from: .bottom))
      }
      .frame(maxHeight: .infinity, alignment: .top)
    }
  }

  /// One plan in a line: the stock, its zone, and how far the price has to go.
  private func compactRow(_ status: TargetStatus) -> some View {
    HStack(spacing: 10) {
      WidgetBadge(symbol: status.target.symbol, size: 26)
      VStack(alignment: .leading, spacing: 0) {
        Text(status.target.symbol)
          .font(.subheadline.bold())
        Text(compactSummary(status))
          .font(.caption.weight(.semibold))
          .foregroundStyle(status.target.rule.kind.side.brandColor)
          .minimumScaleFactor(0.6)
      }
      .lineLimit(1)
      Spacer(minLength: 4)
      WidgetDistance(status: status, size: .footnote)
    }
    .padding(.horizontal, 10)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Glance.tile, in: .rect(cornerRadius: 12, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  /// One plan with room to breathe: also today's price, and the ruler showing where it sits against the zone.
  private func detailedRow(_ status: TargetStatus) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        WidgetBadge(symbol: status.target.symbol, size: 30)
        VStack(alignment: .leading, spacing: 1) {
          Text(status.target.symbol)
            .font(.subheadline.bold())
          Text(compactSummary(status))
            .font(.caption.weight(.semibold))
            .foregroundStyle(status.target.rule.kind.side.brandColor)
            .minimumScaleFactor(0.6)
        }
        .lineLimit(1)
        Spacer(minLength: 4)
        VStack(alignment: .trailing, spacing: 1) {
          WidgetDistance(status: status)
          if let quote = status.quote {
            Text("Now \(compactPrice(quote.price, currency: quote.currency))")
              .font(.caption.monospacedDigit())
              .foregroundStyle(Glance.secondary)
              .lineLimit(1)
              .contentTransition(.numericText(value: quote.price))
          }
        }
      }
    }
    .padding(.horizontal, 12)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Glance.tile, in: .rect(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  private var empty: some View {
    VStack(spacing: 8) {
      WidgetOwl(size: 44, isAsleep: isPreview ? false : nil)
      Text("Set a buy zone in Owlfolio and Dippy will watch it.")
        .font(.caption.weight(.semibold))
        .multilineTextAlignment(.center)
        .foregroundStyle(Glance.secondary)
    }
  }

  // MARK: Accessories

  @ViewBuilder
  private var rectangular: some View {
    if let status = entry.statuses.first {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          OwlMark().frame(width: 12)
          Text("\(status.target.symbol) · \(distanceText(status.distance))")
            .font(.headline)
        }
        .widgetAccentable()
        Text(status.summary)
          .font(.caption)
          .lineLimit(1)
        Gauge(value: status.progress) { EmptyView() }
          .gaugeStyle(.accessoryLinearCapacity)
      }
    } else {
      Text("No plans yet")
    }
  }

  @ViewBuilder
  private var circular: some View {
    if let status = entry.statuses.first {
      Gauge(value: status.progress) {
        Text(status.target.symbol)
      } currentValueLabel: {
        Text(status.target.symbol.prefix(4))
          .minimumScaleFactor(0.5)
      }
      .gaugeStyle(.accessoryCircularCapacity)
    } else {
      Image(systemName: "scope")
    }
  }

  private var inline: some View {
    if let status = entry.statuses.first {
      Text("\(status.target.symbol) \(distanceText(status.distance)) · \(status.target.rule.kind.title.lowercased())")
    } else {
      Text("Owlfolio: no plans")
    }
  }
}
