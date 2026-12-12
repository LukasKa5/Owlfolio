import SwiftUI
import WidgetKit

/// Something no other stock app puts on a Home Screen: the chance your closest plan actually happens in the next 30
/// days, worked out from a year of the stock's real moves. Pro, like the odds in the app.
struct OddsWidget: Widget {
  let kind = "OddsWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: OddsProvider()) { entry in
      OddsWidgetView(entry: entry)
    }
    .configurationDisplayName("Your Odds")
    .description("The chance your closest plan is reached in the next 30 days.")
    .supportedFamilies(WidgetData.families([.systemSmall, .systemMedium]))
  }
}

struct OddsEntry: TimelineEntry {
  var date: Date
  var symbol: String?
  var summary: String?
  var chance: Double?
  var distance: Double?
  var isBuy = true
  var isPro: Bool
}

struct OddsProvider: TimelineProvider {
  func placeholder(in context: Context) -> OddsEntry { .sample }

  func getSnapshot(in context: Context, completion: @escaping (OddsEntry) -> Void) {
    let entry = Self.entry(quotes: TargetSnapshotStore.loadQuotes())
    completion(entry.symbol == nil && context.isPreview ? .sample : entry)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<OddsEntry>) -> Void) {
    Task {
      let quotes = await WidgetData.quotes(for: TargetSnapshotStore.loadTargets().map(\.symbol))
      completion(Timeline(entries: [Self.entry(quotes: quotes)], policy: WidgetData.policy))
    }
  }

  static func entry(quotes: [String: Quote]) -> OddsEntry {
    let isPro = AppGroup.defaults.bool(forKey: "isPro") || UserDefaults.standard.bool(forKey: "isPro")
    let candidates = TargetStatus.sorted(targets: TargetSnapshotStore.loadTargets(), quotes: quotes)
      .filter { ($0.distance ?? 0) > 0 && ($0.target.rule.kind.isZone || $0.target.rule.kind == .priceBelow || $0.target.rule.kind == .priceAbove) }
    for status in candidates {
      guard let quote = status.quote, let odds = AlertOdds(rule: status.target.rule, quote: quote) else { continue }
      return OddsEntry(date: .now, symbol: status.target.symbol, summary: status.summary, chance: odds.monthChance,
                       distance: status.distance, isBuy: status.target.rule.kind.side == .buy, isPro: isPro)
    }
    // Every zone already reached: that's a sure thing, worth showing rather than an empty widget.
    if let reached = TargetStatus.sorted(targets: TargetSnapshotStore.loadTargets(), quotes: quotes)
      .first(where: { $0.distance == 0 && $0.target.rule.kind.isZone }) {
      return OddsEntry(date: .now, symbol: reached.target.symbol, summary: reached.summary, chance: 1, distance: 0,
                       isBuy: reached.target.rule.kind.side == .buy, isPro: isPro)
    }
    return OddsEntry(date: .now, isPro: isPro)
  }
}

extension OddsEntry {
  static let sample = OddsEntry(date: .now, symbol: "NVDA", summary: "Buy between $206.35 and $217.80", chance: 0.66,
                                distance: 0.047, isPro: true)
}

struct OddsWidgetView: View {
  var entry: OddsEntry
  @Environment(\.widgetFamily) private var family

  var body: some View {
    Group {
      if let symbol = entry.symbol, let chance = entry.chance {
        if family == .systemMedium {
          VStack(alignment: .leading, spacing: 8) {
            WidgetHeader("Your Odds")
            HStack(spacing: 18) {
              ring(chance, size: 92)
              details(symbol)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
          }
        } else {
          VStack(spacing: 6) {
            WidgetHeader("Your Odds")
            ring(chance, size: 80)
              .frame(maxHeight: .infinity)
            Text(entry.distance == 0 ? "\(symbol) is in your zone" : "\(symbol) in 30 days")
              .font(.caption.weight(.semibold))
              .foregroundStyle(Glance.secondary)
              .lineLimit(1)
              .minimumScaleFactor(0.7)
          }
        }
      } else {
        VStack(spacing: 8) {
          WidgetOwl(size: 40)
          Text("Set a buy or sell zone and Dippy works out your odds.")
            .font(.caption.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(Glance.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .foregroundStyle(Glance.text)
    .dipwiseWidgetBackground()
    .widgetURL(URL(string: entry.symbol.map { "dipwise://stock/\($0)" } ?? "dipwise://alerts"))
  }

  private func ring(_ chance: Double, size: CGFloat) -> some View {
    let tint = entry.isBuy ? Glance.buy : Glance.sell
    return ZStack {
      Circle().stroke(Glance.track, lineWidth: size * 0.1)
      Circle()
        .trim(from: 0, to: entry.isPro ? chance : 0.66)
        .stroke(tint, style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
        .rotationEffect(.degrees(-90))
      if entry.isPro {
        Text(chance.formatted(.percent.precision(.fractionLength(0))))
          .font(.system(size: size * 0.26, weight: .bold, design: .rounded).monospacedDigit())
          .minimumScaleFactor(0.6)
          .contentTransition(.numericText(value: chance))
      } else {
        Image(systemName: "lock.fill")
          .font(.system(size: size * 0.22, weight: .semibold))
          .foregroundStyle(Glance.secondary)
      }
    }
    .frame(width: size, height: size)
  }

  private func details(_ symbol: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(symbol)
        .font(.title3.bold())
      if let summary = entry.summary {
        Text(summary)
          .font(.caption)
          .foregroundStyle(Glance.secondary)
          .lineLimit(2)
          .minimumScaleFactor(0.8)
      }
      Text(entry.distance == 0 ? "In your zone now" : (entry.isPro ? "Chance of reaching it in 30 days" : "See your odds with Owlfolio Pro"))
        .font(.caption2.weight(.semibold))
        .foregroundStyle(entry.isBuy ? Glance.buy : Glance.sell)
        .lineLimit(2)
    }
  }
}
