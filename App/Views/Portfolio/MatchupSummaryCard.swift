import SwiftData
import SwiftUI

/// "You vs the Market" at a glance: two numbers, two lines, one sentence. Everything else lives one tap away in the
/// full comparison, so the card reads in a second.
struct MatchupSummaryCard: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @AppStorage(BenchmarkChoice.symbolKey) private var benchmark = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var benchmarkName = "S&P 500 (SPY)"
  /// Worked out once per price update, not on every redraw of Home.
  @State private var matchup: MarketMatchup?

  private var shortName: String { benchmarkName.components(separatedBy: " (").first ?? benchmarkName }
  private let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())

  var body: some View {
    // A real container, not a Group: modifiers on an empty Group never run, so the task would never load the card.
    VStack(spacing: 0) {
      if let matchup {
        VStack(alignment: .leading, spacing: 14) {
          SectionHeader(title: "You vs the Market")
          NavigationLink {
            MarketMatchupView()
          } label: {
            card(matchup)
          }
          .buttonStyle(.plain)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .task(id: MatchupKey(updated: quotes.lastUpdated, holdings: holdings.count, benchmark: benchmark, rates: quotes.rates.count)) {
      let missing = ([benchmark] + holdings.map(\.symbol)).filter { quotes[$0] == nil }
      // Prices or exchange rates not loaded yet (the rates come with a refresh): load them, so the card never waits.
      if !missing.isEmpty || quotes.rates.isEmpty { await quotes.refresh(symbols: missing.isEmpty ? [benchmark] : missing) }
      matchup = MarketMatchup.make(holdings: holdings, quotes: quotes, benchmark: benchmark)
    }
  }

  private func card(_ matchup: MarketMatchup) -> some View {
    let result = matchup.returns(.year)
    let gap = result.you - result.market
    let points = abs(gap * 100).formatted(.number.precision(.fractionLength(1)))
    return VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top, spacing: 16) {
        figure(title: String(localized: "You"), value: result.you, color: Brand.mint)
        figure(title: shortName, value: result.market, color: .white.opacity(0.75))
      }

      MatchupChart(points: matchup.points(.year), marketName: shortName, isCompact: true)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 96)
        .allowsHitTesting(false)

      HStack(spacing: 8) {
        Text(gap >= 0 ? "\(points) points ahead over 12 months" : "\(points) points behind over 12 months")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(gap >= 0 ? Brand.mint : .white.opacity(0.9))
        Spacer(minLength: 8)
        Image(systemName: "chevron.forward")
          .font(.footnote.weight(.bold))
          .foregroundStyle(.white.opacity(0.6))
          .accessibilityHidden(true)
      }
    }
    .padding(20)
    .heroCardStyle()
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityHint("Opens the full comparison")
  }

  /// One big number with a line swatch matching the chart, so the legend is the number itself.
  private func figure(title: String, value: Double, color: Color) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Capsule().fill(color).frame(width: 12, height: 4)
        Text(title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white.opacity(0.75))
          .lineLimit(1)
          .dipwiseScale(0.8)
      }
      Text(value, format: signed)
        .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
        .foregroundStyle(.white)
        .lineLimit(1)
        .dipwiseScale(0.6)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct MatchupKey: Equatable {
  var updated: Date?
  var holdings: Int
  var benchmark: String
  /// Exchange rates arrive after prices; until then, foreign positions can't be valued.
  var rates: Int
}
