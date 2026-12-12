import AppIntents
import Charts
import SwiftUI
import WidgetKit

extension View {
  /// Widgets use the same solid navy as the app's hero cards and icon. The Home Screen lays its own light glass over
  /// a widget's container background, which turned the navy a pale slate, so the navy is also painted under the
  /// content itself, edge to edge, where the system leaves it alone. In tinted and clear Home Screens the system
  /// still removes it, as it should.
  func dipwiseWidgetBackground() -> some View {
    modifier(WidgetNavy())
  }
}

private struct WidgetNavy: ViewModifier {
  @Environment(\.widgetRenderingMode) private var renderingMode
  @Environment(\.showsWidgetContainerBackground) private var showsBackground

  func body(content: Content) -> some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        if renderingMode == .fullColor && showsBackground {
          Glance.background.padding(-60)
        }
      }
      .containerBackground(for: .widget) { Glance.background }
  }
}

/// The top row every Dipwise widget shares: what the widget shows on the leading side, and Dippy in the top
/// trailing corner, always the same size and in the same place, so every widget reads as Dipwise at a glance.
struct WidgetHeader<Leading: View, Accessory: View>: View {
  /// In the app's previews Dippy is always awake.
  var isPreview = false
  @ViewBuilder var leading: Leading
  @ViewBuilder var accessory: Accessory

  var body: some View {
    HStack(spacing: 6) {
      leading
        .layoutPriority(1)
      Spacer(minLength: 4)
      accessory
      WidgetOwl(size: 20, isAsleep: isPreview ? false : nil)
    }
    .frame(height: 24)
  }
}

extension WidgetHeader where Leading == WidgetTitle, Accessory == EmptyView {
  init(_ title: LocalizedStringKey, isPreview: Bool = false) {
    self.init(isPreview: isPreview) { WidgetTitle(text: title) } accessory: { EmptyView() }
  }
}

extension WidgetHeader where Leading == WidgetTitle {
  init(_ title: LocalizedStringKey, isPreview: Bool = false, @ViewBuilder accessory: () -> Accessory) {
    self.init(isPreview: isPreview, leading: { WidgetTitle(text: title) }, accessory: accessory)
  }
}

/// A widget's name, small and quiet, the same on every widget.
struct WidgetTitle: View {
  var text: LocalizedStringKey

  var body: some View {
    Text(text)
      .font(.caption.weight(.bold))
      .foregroundStyle(Glance.secondary)
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }
}

/// A small round button in a widget's header, like Refresh or Next.
struct WidgetHeaderButton<Intent: AppIntent>: View {
  var title: LocalizedStringKey
  var systemImage: String
  var intent: Intent

  var body: some View {
    Button(intent: intent) {
      Label(title, systemImage: systemImage)
        .labelStyle(.iconOnly)
        .font(.caption2.weight(.heavy))
        .foregroundStyle(Glance.secondary)
        .frame(width: 22, height: 22)
        .background(Glance.tile, in: .circle)
    }
    .buttonStyle(.plain)
  }
}

/// The soft inset tile used on the app's navy cards.
struct WidgetTile<Content: View>: View {
  var padding: CGFloat = 8
  @ViewBuilder var content: Content

  var body: some View {
    content
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Glance.tile, in: .rect(cornerRadius: 12, style: .continuous))
  }
}

/// Small dots showing which of several plans is on screen.
struct WidgetPageDots: View {
  var count: Int
  var index: Int

  var body: some View {
    HStack(spacing: 4) {
      ForEach(0..<min(count, 6), id: \.self) { dot in
        Capsule()
          .fill(dot == index % min(count, 6) ? Glance.text : Glance.track)
          .frame(width: dot == index % min(count, 6) ? 10 : 4, height: 4)
      }
    }
    .accessibilityHidden(true)
  }
}

/// A day change as a small green or red pill.
struct WidgetChangePill: View {
  var change: Double

  var body: some View {
    Text(changeText(change))
      .font(.caption2.weight(.bold).monospacedDigit())
      .foregroundStyle(change >= 0 ? Glance.buy : Glance.sell)
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background((change >= 0 ? Glance.buy : Glance.sell).opacity(0.18), in: .capsule)
      .lineLimit(1)
      .fixedSize()
      .contentTransition(.numericText(value: change))
  }
}

struct WidgetSparkline: View {
  var values: [Double]
  var zones: [AlertRule] = []

  var body: some View {
    let isUp = (values.last ?? 0) >= (values.first ?? 0)
    let bounds = values + zones.flatMap { [$0.lower, max($0.lower, $0.upper)] }
    Chart {
      ForEach(Array(zones.enumerated()), id: \.offset) { _, zone in
        RectangleMark(yStart: .value("Low", zone.lower), yEnd: .value("High", max(zone.lower * 1.003, zone.upper)))
          .foregroundStyle(zone.kind.side.brandColor.opacity(0.3))
      }
      ForEach(Array(values.enumerated()), id: \.offset) { index, value in
        LineMark(x: .value("Day", index), y: .value("Price", value))
          .foregroundStyle(isUp ? Glance.buy : Glance.sell)
          .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
          .interpolationMethod(.monotone)
      }
    }
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .chartYScale(domain: (bounds.min() ?? 0) * 0.995...max((bounds.max() ?? 1) * 1.005, (bounds.min() ?? 0) + 0.0001))
  }
}

/// Loads cached quotes, refreshes them from the network, and saves them back for the app.
enum WidgetData {
  static func quotes(for symbols: [String]) async -> [String: Quote] {
    var quotes = TargetSnapshotStore.loadQuotes()
    let fresh = await QuoteService().quotes(for: symbols + [Benchmark.symbol])
    if let market = fresh[Benchmark.symbol] { Benchmark.quote = market }
    if !fresh.isEmpty {
      quotes.merge(fresh) { _, new in new }
      TargetSnapshotStore.save(quotes: quotes)
    }
    return quotes
  }

  /// When a widget asks for fresh prices again: every 15 minutes while the US market is open, which is as often as
  /// the prices themselves change, then just after the close for the final prices, and otherwise every two hours (for
  /// crypto and markets in other time zones) or at the next open, whichever comes first. That stays well inside the
  /// daily refresh budget WidgetKit gives each widget. The app also reloads the widgets whenever it gets new prices.
  static func nextRefresh(after now: Date = .now) -> Date {
    if MarketClock.isOpen(at: now) {
      return min(now.addingTimeInterval(15 * 60), MarketClock.nextChange(after: now).addingTimeInterval(5 * 60))
    }
    return min(now.addingTimeInterval(2 * 3600), MarketClock.nextChange(after: now).addingTimeInterval(2 * 60))
  }

  static var policy: TimelineReloadPolicy { .after(nextRefresh()) }

  /// How often rotating widgets move on to the next stock.
  static let rotation: TimeInterval = 5 * 60

  /// Entry dates every few minutes until the next refresh, for widgets that page through several stocks.
  static func rotationDates(from start: Date = .now) -> [Date] {
    let end = nextRefresh(after: start)
    let count = max(1, min(24, Int(end.timeIntervalSince(start) / rotation)))
    return (0..<count).map { start.addingTimeInterval(Double($0) * rotation) }
  }

  /// The sizes a widget offers, the same on iPhone, iPad and Mac. The extra large sizes, for iPad and the Mac desktop,
  /// only where a widget has its own layout for them, so none of them is ever a small widget stretched to fit.
  static func families(_ base: [WidgetFamily], extraLarge: Bool = false, accessories: [WidgetFamily] = []) -> [WidgetFamily] {
    var families = base
    if extraLarge {
      families.append(.systemExtraLarge)
      if #available(iOS 27.0, macOS 27.0, *) { families.append(.systemExtraLargePortrait) }
    }
    return families + accessories
  }

  /// Lock Screen sizes, which only exist on iPhone and iPad.
  #if os(iOS)
  static let lockScreen: [WidgetFamily] = [.accessoryRectangular, .accessoryInline]
  static let lockScreenWithCircle: [WidgetFamily] = [.accessoryRectangular, .accessoryCircular, .accessoryInline]
  #else
  static let lockScreen: [WidgetFamily] = []
  static let lockScreenWithCircle: [WidgetFamily] = []
  #endif
}

extension WidgetFamily {
  /// The extra large portrait size, which only exists from iOS 27 and macOS 27.
  var isExtraLargePortrait: Bool {
    if #available(iOS 27.0, macOS 27.0, *) { return self == .systemExtraLargePortrait }
    return false
  }
}

/// How far a plan has to go, in one short phrase: "4.2% away", or a filled "In zone" tag once it's there.
struct WidgetDistance: View {
  var status: TargetStatus
  var size: Font.TextStyle = .subheadline

  var body: some View {
    let color = status.target.rule.kind.side.brandColor
    Group {
      if status.distance == 0 {
        Text("In zone")
          .font(.caption.weight(.heavy))
          .foregroundStyle(Glance.background)
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
          .background(color, in: .capsule)
      } else {
        Text("\(distanceText(status.distance)) away")
          .font(.system(size, design: .rounded).weight(.bold).monospacedDigit())
          .foregroundStyle((status.distance ?? 1) < 0.035 ? color : Glance.text)
          .contentTransition(.numericText(value: status.distance ?? 0))
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.6)
    .fixedSize(horizontal: true, vertical: false)
  }
}

/// One stock in a list: its logo, ticker and name, then today's price and move.
struct WidgetMoverRow: View {
  var quote: Quote
  var badge: CGFloat = 26

  var body: some View {
    HStack(spacing: 10) {
      WidgetBadge(symbol: quote.symbol, size: badge)
      VStack(alignment: .leading, spacing: 0) {
        Text(quote.symbol)
          .font(.subheadline.bold())
        Text(quote.name)
          .font(.caption2)
          .foregroundStyle(Glance.secondary)
      }
      .lineLimit(1)
      Spacer(minLength: 6)
      Text(compactPrice(quote.price, currency: quote.currency))
        .font(.footnote.weight(.semibold).monospacedDigit())
        .lineLimit(1)
        .fixedSize()
        .contentTransition(.numericText(value: quote.price))
      WidgetChangePill(change: quote.change)
        .frame(minWidth: 58, alignment: .trailing)
    }
    .accessibilityElement(children: .combine)
  }
}
