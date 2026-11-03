import SwiftData
import SwiftUI

/// Settings' invitation to Pro, for people who don't have it. Rather than a list of promises, it plays four short
/// moments from Pro, built from the user's own portfolio where it can: the odds of their closest plan, what a crash
/// would cost them, the alerts they're missing, and whether they're beating the market. It turns by itself, can be
/// swiped or picked with the dots, and the whole card is one button.
struct ProAdCard: View {
  var action: () -> Void
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var page = 0
  @State private var shown = false

  private var slides: [ProSlide] {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    var slides: [ProSlide] = []
    if let odds = closestOdds { slides.append(.odds(symbol: odds.symbol, chance: odds.chance)) }
    if summary.hasPositions { slides.append(.crash(loss: (summary.totalValue * 0.2).formatted(.currency(code: quotes.baseCurrency).precision(.fractionLength(0))))) }
    slides.append(.alerts)
    slides.append(.market)
    return slides
  }

  /// The user's closest plan and its odds, when there's enough history to work them out.
  private var closestOdds: (symbol: String, chance: Double)? {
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
    let slides = slides
    let current = slides[min(page, slides.count - 1)]
    Button(action: action) {
      VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .top) {
          VStack(alignment: .leading, spacing: 6) {
            ProBadge()
            Text("Let Dippy watch everything")
              .font(.title2.bold())
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 8)
          LivelyOwl(mood: .calm)
            .frame(width: 62, height: 72)
        }

        ZStack(alignment: .topLeading) {
          current.view(isShown: shown)
            .id(page)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .padding(16)
        .background(.white.opacity(0.07), in: .rect(cornerRadius: 20, style: .continuous))
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
        .gesture(DragGesture(minimumDistance: 20).onEnded { value in
          if value.translation.width < -30 { go(to: page + 1, of: slides.count) }
          if value.translation.width > 30 { go(to: page - 1, of: slides.count) }
        })
        .accessibilityElement(children: .combine)

        HStack(spacing: 8) {
          ForEach(slides.indices, id: \.self) { index in
            Button {
              go(to: index, of: slides.count)
            } label: {
              Capsule()
                .fill(index == page ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(.white.opacity(0.25)))
                .frame(width: index == page ? 22 : 8, height: 8)
                .frame(minWidth: 24, minHeight: 24)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(slides[index].name)
          }
          Spacer()
        }

        VStack(spacing: 8) {
          Text("See Dipwise Pro")
            .font(.headline)
            .foregroundStyle(Palette.onTint)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Palette.buy, in: .capsule)
          Text("7 days free on the yearly plan. Cancel anytime.")
            .font(.footnote.weight(.medium))
            .foregroundStyle(.white.opacity(0.8))
        }
      }
      .padding(20)
      .foregroundStyle(.white)
      .background {
        ZStack(alignment: .topTrailing) {
          Brand.nightMiddle
          // The icon's moon, quietly in the corner.
          RadialGradient(colors: [Palette.buy.opacity(0.22), .clear], center: .topTrailing, startRadius: 0, endRadius: 260)
        }
      }
      .clipShape(.rect(cornerRadius: 28, style: .continuous))
      .contentShape(.rect(cornerRadius: 28))
    }
    .buttonStyle(.plain)
    .environment(\.colorScheme, .dark)
    .accessibilityHint("Shows Dipwise Pro")
    .onAppear { withAnimation(.smooth(duration: 1).delay(0.2)) { shown = true } }
    .task(id: page) {
      guard !reduceMotion else { return }
      try? await Task.sleep(for: .seconds(5))
      go(to: page + 1, of: slides.count)
    }
  }

  private func go(to index: Int, of count: Int) {
    shown = false
    withAnimation(.smooth(duration: 0.45)) { page = (index + count) % count }
    withAnimation(.smooth(duration: 1).delay(0.35)) { shown = true }
  }
}

/// One moment from Pro.
private enum ProSlide {
  case odds(symbol: String, chance: Double)
  case crash(loss: String)
  case alerts
  case market

  var name: LocalizedStringKey {
    switch self {
    case .odds: "Your odds"
    case .crash: "Crash test"
    case .alerts: "Smart alerts"
    case .market: "You vs the market"
    }
  }

  @ViewBuilder
  func view(isShown: Bool) -> some View {
    switch self {
    case .odds(let symbol, let chance):
      HStack(spacing: 16) {
        ZStack {
          Circle().stroke(.white.opacity(0.14), lineWidth: 8)
          Circle()
            .trim(from: 0, to: isShown ? chance : 0)
            .stroke(Palette.buy, style: StrokeStyle(lineWidth: 8, lineCap: .round))
            .rotationEffect(.degrees(-90))
          Text(chance.formatted(.percent.precision(.fractionLength(0))))
            .font(.title3.bold().monospacedDigit())
        }
        .frame(width: 84, height: 84)
        VStack(alignment: .leading, spacing: 4) {
          Text("Your odds").font(.caption.weight(.bold)).foregroundStyle(Palette.buy)
          Text("\(symbol) has a \(chance.formatted(.percent.precision(.fractionLength(0)))) chance of reaching your plan within 30 days.")
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
          Text("Pro works this out for every alert.").font(.footnote).foregroundStyle(.white.opacity(0.8))
        }
      }
    case .crash(let loss):
      VStack(alignment: .leading, spacing: 8) {
        Text("Crash test").font(.caption.weight(.bold)).foregroundStyle(Palette.amber)
        Text("If the market fell 20% tomorrow").font(.headline)
        Text(loss)
          .font(.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit())
          .foregroundStyle(Palette.sell)
          .lineLimit(1)
          .dipwiseScale(0.6)
          .opacity(isShown ? 1 : 0)
          .scaleEffect(isShown ? 1 : 0.9, anchor: .leading)
        Text("is what a plain 20% fall would take. Pro adjusts it for how your stocks really move, and shows your biggest risks.")
          .font(.footnote).foregroundStyle(.white.opacity(0.8))
          .fixedSize(horizontal: false, vertical: true)
      }
    case .alerts:
      VStack(alignment: .leading, spacing: 10) {
        Text("Smart alerts").font(.caption.weight(.bold)).foregroundStyle(Palette.buy)
        Text("24 more ways for Dippy to tap you").font(.headline)
        FlowLayout(spacing: 6) {
          ForEach(Array(["RSI oversold", "Golden cross", "Trailing stop", "MACD turns up", "New 52-week low", "Volume spike", "Top investor buys"].enumerated()), id: \.offset) { index, title in
            Text(LocalizedStringKey(title))
              .font(.caption.weight(.semibold))
              .padding(.horizontal, 10)
              .padding(.vertical, 6)
              .background(Palette.buy.opacity(0.16), in: .capsule)
              .foregroundStyle(Palette.buy)
              .opacity(isShown ? 1 : 0)
              .offset(y: isShown ? 0 : 8)
              .animation(.smooth.delay(Double(index) * 0.06), value: isShown)
          }
        }
      }
    case .market:
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("You vs the market").font(.caption.weight(.bold)).foregroundStyle(Palette.buy)
          Spacer()
          Text("Example").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.7))
        }
        Text("Are you beating the S&P 500?").font(.headline)
        ZStack {
          MarketLine(points: [0.1, 0.18, 0.15, 0.3, 0.42, 0.38, 0.55, 0.62, 0.74, 0.82])
            .trim(from: 0, to: isShown ? 1 : 0)
            .stroke(Palette.buy, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
          MarketLine(points: [0.1, 0.14, 0.2, 0.24, 0.3, 0.33, 0.4, 0.44, 0.5, 0.56])
            .trim(from: 0, to: isShown ? 1 : 0)
            .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [4, 4]))
        }
        .frame(height: 56)
        HStack(spacing: 14) {
          Label("You", systemImage: "circle.fill").foregroundStyle(Palette.buy)
          Label("S&P 500", systemImage: "circle.dotted").foregroundStyle(.white.opacity(0.8))
        }
        .font(.caption.weight(.semibold))
      }
    }
  }
}

/// A simple rising line through evenly spaced points from 0 to 1.
private struct MarketLine: Shape {
  var points: [Double]

  func path(in rect: CGRect) -> Path {
    Path { path in
      for (index, value) in points.enumerated() {
        let point = CGPoint(x: rect.width * Double(index) / Double(points.count - 1), y: rect.height * (1 - value))
        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
    }
  }
}
