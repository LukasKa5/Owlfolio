import SwiftData
import SwiftUI

/// Settings' invitation to Pro, for people who don't have it. Instead of a promise it shows something true about the
/// user's own plan: the chance of it happening, the kind of answer Pro is full of. The whole card is one button.
struct ProAdCard: View {
  var action: () -> Void
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var ringProgress = 0.0

  /// The user's closest plan and its odds, when there's enough history to work them out.
  private var insight: (symbol: String, chance: Double)? {
    holdings.flatMap(\.activeAlerts)
      .compactMap { alert -> (symbol: String, chance: Double, distance: Double)? in
        guard let quote = quotes[alert.symbol], let distance = alert.distance(for: quote), distance > 0,
              let odds = AlertOdds(rule: alert.rule, quote: quote) else { return nil }
        return (alert.symbol, odds.monthChance, distance)
      }
      .min { $0.distance < $1.distance }
      .map { ($0.symbol, $0.chance) }
  }

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 16) {
        HStack(alignment: .top) {
          VStack(alignment: .leading, spacing: 6) {
            ProBadge()
            Text("Let Dippy watch everything")
              .font(.title2.bold())
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 8)
          LivelyOwl(mood: .calm)
            .frame(width: 66, height: 76)
        }
        if let insight {
          HStack(spacing: 14) {
            ZStack {
              Circle().stroke(.white.opacity(0.14), lineWidth: 6)
              Circle()
                .trim(from: 0, to: ringProgress * insight.chance)
                .stroke(Palette.buy, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
              Text(insight.chance.formatted(.percent.precision(.fractionLength(0))))
                .font(.subheadline.bold().monospacedDigit())
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(8)
            }
            .frame(width: 60, height: 60)
            .accessibilityHidden(true)
            Text("That's the chance \(insight.symbol) reaches your plan within 30 days. Pro shows you this for every alert.")
              .font(.subheadline.weight(.medium))
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(12)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(.white.opacity(0.08), in: .rect(cornerRadius: 18, style: .continuous))
          .accessibilityElement(children: .combine)
          .onAppear {
            if reduceMotion {
              ringProgress = 1
            } else {
              withAnimation(.smooth(duration: 1.1).delay(0.2)) { ringProgress = 1 }
            }
          }
        }
        VStack(alignment: .leading, spacing: 8) {
          row("bell.badge.fill", "Every smart alert, on every stock")
          row("chart.line.uptrend.xyaxis", "Your odds and your portfolio's risk")
          row("person.3.fill", "The full flock report")
        }
        Text("See Dipwise Pro")
          .font(.headline)
          .foregroundStyle(Palette.onTint)
          .frame(maxWidth: .infinity, minHeight: 48)
          .background(Palette.buy, in: .capsule)
      }
      .padding(18)
      .foregroundStyle(.white)
      .background(Brand.nightMiddle)
      .clipShape(.rect(cornerRadius: 26, style: .continuous))
      .contentShape(.rect(cornerRadius: 26))
    }
    .buttonStyle(.plain)
    .environment(\.colorScheme, .dark)
    .accessibilityHint("Shows Dipwise Pro")
  }

  private func row(_ image: String, _ title: LocalizedStringKey) -> some View {
    HStack(spacing: 10) {
      Image(systemName: image)
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Palette.buy)
        .frame(width: 22)
        .accessibilityHidden(true)
      Text(title)
        .font(.subheadline.weight(.medium))
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
