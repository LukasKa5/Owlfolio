import SwiftUI

/// You next to another member: how alike your mixes are, how both did over a year, and the stocks that make the
/// difference. No other portfolio tracker shows what a better-performing investor holds that you don't.
struct PortfolioCompareCard: View {
  var comparison: PortfolioComparison
  var theirName: String

  private let percent = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(0))
  private let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack(spacing: 18) {
        OverlapRing(value: comparison.overlap)
          .frame(width: 84, height: 84)
        VStack(alignment: .leading, spacing: 4) {
          Text("Alike")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
          Text(verdict)
            .font(.title3.bold())
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }
      .accessibilityElement(children: .combine)

      HStack(spacing: 10) {
        returnTile(title: "You", value: comparison.mine.yearReturn)
        returnTile(title: LocalizedStringKey(theirName), value: comparison.theirs.yearReturn)
      }

      if !comparison.onlyTheirs.isEmpty {
        group(title: "Only \(theirName) owns", positions: comparison.onlyTheirs.prefix(5).map { ($0.symbol, $0.weight) }, tint: Brand.mint)
      }
      if !comparison.shared.isEmpty {
        group(title: "You both own", positions: comparison.shared.prefix(5).map { ($0.symbol, $0.theirs) }, tint: Palette.buy)
      }
      if !comparison.onlyMine.isEmpty {
        group(title: "Only you own", positions: comparison.onlyMine.prefix(5).map { ($0.symbol, $0.weight) }, tint: Palette.amber)
      }
    }
    .padding(18)
    .cardStyle()
  }

  private var verdict: LocalizedStringKey {
    switch comparison.overlap {
    case 0.6...: "Almost the same mix"
    case 0.3..<0.6: "Quite alike"
    case 0.1..<0.3: "A few stocks in common"
    default: "Very different"
    }
  }

  private func returnTile(title: LocalizedStringKey, value: Double?) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.caption.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
      Text(value.map { $0.formatted(signed) } ?? "—")
        .font(.title3.bold().monospacedDigit())
        .foregroundStyle((value ?? 0) >= 0 ? Palette.gain : Palette.loss)
      Text("past 12 months")
        .font(.caption2)
        .foregroundStyle(Palette.secondaryText)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  private func group(title: LocalizedStringKey, positions: [(String, Double)], tint: Color) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(title)
        .font(.subheadline.weight(.semibold))
        .accessibilityAddTraits(.isHeader)
      ForEach(positions, id: \.0) { symbol, weight in
        NavigationLink {
          FlockDetailView(symbol: symbol)
        } label: {
          HStack(spacing: 12) {
            TickerBadge(symbol: symbol, size: 30)
            Text(symbol)
              .font(.subheadline.weight(.semibold))
            Spacer()
            Text(weight, format: percent)
              .font(.subheadline.weight(.semibold).monospacedDigit())
              .foregroundStyle(tint)
            Image(systemName: "chevron.forward")
              .font(.caption.weight(.semibold))
              .foregroundStyle(Palette.secondaryText)
              .accessibilityHidden(true)
          }
          .frame(minHeight: 36)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
      }
    }
  }
}

/// A ring filled to how much two portfolios share, with the number in the middle.
struct OverlapRing: View {
  var value: Double

  var body: some View {
    ZStack {
      Circle().stroke(.quaternary, lineWidth: 9)
      Circle()
        .trim(from: 0, to: max(0.02, value))
        .stroke(Palette.buy, style: StrokeStyle(lineWidth: 9, lineCap: .round))
        .rotationEffect(.degrees(-90))
      Text(value, format: .percent.precision(.fractionLength(0)))
        .font(.system(.title3, design: .rounded, weight: .heavy).monospacedDigit())
        .minimumScaleFactor(0.6)
        .padding(10)
    }
    .accessibilityElement()
    .accessibilityLabel("Portfolio overlap")
    .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
  }
}
