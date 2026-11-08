import SwiftData
import SwiftUI

/// "You vs the Market" at a glance: who's ahead this year, both lines, and the gap over every period. Tapping opens
/// the full comparison.
struct MatchupSummaryCard: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @AppStorage(BenchmarkChoice.symbolKey) private var benchmark = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var benchmarkName = "S&P 500 (SPY)"

  private var shortName: String { benchmarkName.components(separatedBy: " (").first ?? benchmarkName }
  private let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())

  var body: some View {
    let matchup = MarketMatchup.make(holdings: holdings, quotes: quotes, benchmark: benchmark)
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "You vs the Market", subtitle: "Today's mix against \(shortName)") {
        if !subscription.isPro { ProBadge() }
      }
      if let matchup {
        NavigationLink {
          MarketMatchupView()
        } label: {
          content(matchup)
        }
        .buttonStyle(.plain)
      }
    }
    .task(id: benchmark) { await quotes.refresh(symbols: [benchmark]) }
    .opacity(matchup == nil ? 0 : 1)
    .frame(height: matchup == nil ? 0 : nil)
    .accessibilityHidden(matchup == nil)
  }

  private func content(_ matchup: MarketMatchup) -> some View {
    let span: MarketMatchup.Span = .year
    let result = matchup.returns(span)
    let gap = result.you - result.market
    return VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: gap >= 0 ? "trophy.fill" : "tortoise.fill")
          .font(.title3)
          .foregroundStyle(gap >= 0 ? Palette.amber : .white.opacity(0.82))
          .frame(width: 44, height: 44)
          .background(.white.opacity(0.1), in: .circle)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(gap >= 0 ? "Ahead of \(shortName)" : "Behind \(shortName)")
            .font(.headline)
          Text("You \(result.you.formatted(signed)) · \(shortName) \(result.market.formatted(signed)) in 12 months")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.white.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 4)
        Text(gap, format: signed)
          .font(.title3.bold().monospacedDigit())
          .foregroundStyle(gap >= 0 ? Palette.buy : Palette.sell)
      }
      MatchupChart(points: matchup.points(span), marketName: shortName)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 110)
      HStack(spacing: 8) {
        ForEach(MarketMatchup.Span.allCases.filter(matchup.isAvailable)) { span in
          let result = matchup.returns(span)
          let gap = result.you - result.market
          VStack(spacing: 2) {
            Text(span.title)
              .font(.caption2.weight(.semibold))
              .foregroundStyle(.white.opacity(0.7))
            Text(gap, format: signed)
              .font(.caption.weight(.bold).monospacedDigit())
              .foregroundStyle(gap >= 0 ? Palette.buy : Palette.sell)
              .lineLimit(1)
              .dipwiseScale(0.7)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 8)
          .background(.white.opacity(0.08), in: .rect(cornerRadius: 12, style: .continuous))
          .accessibilityElement(children: .combine)
        }
      }
      HStack {
        Text("See the full comparison")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Brand.mint)
        Spacer()
        Image(systemName: "chevron.forward")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(Brand.mint)
      }
    }
    .padding(18)
    .heroCardStyle()
    .contentShape(.rect)
  }
}
