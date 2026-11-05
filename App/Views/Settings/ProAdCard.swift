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

  /// Built once, not on every frame: working out odds runs through a year of prices for every alert, and doing that
  /// while the card animated is what made it stutter on iPhone.
  @State private var slides: [ProSlide] = [.alerts]

  private func makeSlides() -> [ProSlide] {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    let money = { (value: Double) in value.formatted(.currency(code: quotes.baseCurrency).precision(.fractionLength(0))) }
    var slides: [ProSlide] = []
    if let odds = closestOdds { slides.append(.odds(symbol: odds.symbol, chance: odds.chance)) }
    if summary.hasPositions { slides.append(.crash(loss: money(summary.totalValue * 0.2))) }
    if let next = nextEarnings(summary) {
      slides.append(.earnings(symbol: next.symbol, date: next.date, swing: next.swing.map(money)))
    }
    if summary.annualDividendIncome > 0 { slides.append(.income(yearly: money(summary.annualDividendIncome))) }
    slides.append(.alerts)
    slides.append(.market)
    slides.append(.investors)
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

  /// The next report among the stocks the user owns, and what a typical reaction would mean in money.
  private func nextEarnings(_ summary: PortfolioSummary) -> (symbol: String, date: Date, swing: Double?)? {
    summary.positions.compactMap { position -> (symbol: String, date: Date, swing: Double?)? in
      guard let history = EarningsStore.shared.histories[position.holding.symbol], let next = history.next(),
            next.date < .now.addingTimeInterval(45 * 86_400) else { return nil }
      return (position.holding.symbol, next.date, history.typicalMove(quote: position.quote).map { $0 * position.value })
    }
    .min { $0.date < $1.date }
  }

  var body: some View {
    let index = min(page, slides.count - 1)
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
          .frame(width: 62, height: 72)
      }

      // A fixed height, so turning a page never changes the card's size and the list around it stays still.
      // Every slide is always there, cross-fading and gliding by opacity and offset. Inserting and removing views
      // inside a list row isn't animated on iOS, which is why the card used to jump there while the Mac glided.
      ZStack(alignment: .leading) {
        ForEach(slides.indices, id: \.self) { item in
          slides[item].view(isShown: shown && item == index)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(item == index ? 1 : 0)
            .offset(x: item == index ? 0 : (item < index ? -24 : 24))
            .scaleEffect(item == index ? 1 : 0.97, anchor: .leading)
            .blur(radius: item == index ? 0 : 6)
            .allowsHitTesting(item == index)
            .accessibilityHidden(item != index)
        }
      }
      .animation(.smooth(duration: 0.7), value: index)
      .frame(maxWidth: .infinity, minHeight: 176, maxHeight: 176, alignment: .leading)
      .padding(16)
      .background(.white.opacity(0.07), in: .rect(cornerRadius: 20, style: .continuous))
      .contentShape(.rect(cornerRadius: 20))
      .onTapGesture(perform: action)
      .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
        guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
        go(to: index + (value.translation.width < 0 ? 1 : -1), of: slides.count)
      })
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isButton)
      .accessibilityHint("Shows Dipwise Pro")

      HStack(spacing: 4) {
        ForEach(slides.indices, id: \.self) { item in
          Button {
            go(to: item, of: slides.count)
          } label: {
            Capsule()
              .fill(item == index ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(.white.opacity(0.3)))
              .frame(width: item == index ? 22 : 8, height: 8)
              .frame(width: 30, height: 30)
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(slides[item].name)
          .accessibilityAddTraits(item == index ? .isSelected : [])
        }
      }
      .frame(maxWidth: .infinity)

      VStack(spacing: 8) {
        Button(action: action) {
          Text("See Dipwise Pro")
            .font(.headline)
            .foregroundStyle(Palette.onTint)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Palette.buy, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        Text("7 days free on the yearly plan. Cancel anytime.")
          .font(.footnote.weight(.medium))
          .foregroundStyle(.white.opacity(0.8))
      }
    }
    .padding(20)
    .foregroundStyle(.white)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 28, style: .continuous))
    .environment(\.colorScheme, .dark)
    .task(id: holdings.count) { slides = makeSlides() }
    .onAppear { withAnimation(.smooth(duration: 0.9).delay(0.2)) { shown = true } }
    .task(id: page) {
      guard !reduceMotion else { return }
      // Long enough to read every slide in full.
      try? await Task.sleep(for: .seconds(9))
      go(to: index + 1, of: slides.count)
    }
  }

  private func go(to target: Int, of count: Int) {
    shown = false
    page = (target + count) % count
    withAnimation(.smooth(duration: 1.1).delay(0.35)) { shown = true }
  }
}

/// One moment from Pro.
private enum ProSlide {
  case odds(symbol: String, chance: Double)
  case crash(loss: String)
  case earnings(symbol: String, date: Date, swing: String?)
  case income(yearly: String)
  case alerts
  case market
  case investors

  var name: LocalizedStringKey {
    switch self {
    case .odds: "Your odds"
    case .crash: "Crash test"
    case .alerts: "Smart alerts"
    case .market: "You vs the market"
    case .earnings: "Earnings outlook"
    case .income: "Dividend calendar"
    case .investors: "Top investors"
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
    case .earnings(let symbol, let date, let swing):
      VStack(alignment: .leading, spacing: 8) {
        Text("Earnings outlook").font(.caption.weight(.bold)).foregroundStyle(Palette.amber)
        Text("\(symbol) reports \(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))").font(.headline)
        if let swing {
          Text(swing)
            .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
            .foregroundStyle(Palette.amber)
            .opacity(isShown ? 1 : 0)
          Text("is how much a typical reaction moves your position. Pro shows every past report and whether this one could reach your plan.")
            .font(.footnote).foregroundStyle(.white.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
        } else {
          Text("Pro shows every past report, the typical reaction, and whether this one could reach your plan.")
            .font(.subheadline).foregroundStyle(.white.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    case .income(let yearly):
      VStack(alignment: .leading, spacing: 8) {
        Text("Dividend calendar").font(.caption.weight(.bold)).foregroundStyle(Palette.buy)
        Text("Your stocks pay you about").font(.headline)
        Text("\(yearly) a year")
          .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
          .foregroundStyle(Palette.buy)
          .opacity(isShown ? 1 : 0)
        Text("Pro puts every payment on a calendar and shows the year your dividends reach your income goal.")
          .font(.footnote).foregroundStyle(.white.opacity(0.8))
          .fixedSize(horizontal: false, vertical: true)
      }
    case .investors:
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Top investors").font(.caption.weight(.bold)).foregroundStyle(Palette.amber)
          Spacer()
          Text("Example").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.82))
        }
        Text("See what the flock's best investors hold").font(.headline)
        ForEach(Array([("1", "+41%"), ("2", "+36%"), ("3", "+33%")].enumerated()), id: \.offset) { offset, row in
          HStack(spacing: 10) {
            Image(systemName: "trophy.fill").foregroundStyle(offset == 0 ? Palette.amber : .white.opacity(0.82))
            Text("Investor #\(row.0)").font(.subheadline.weight(.semibold))
            Spacer()
            Text(row.1).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Palette.buy)
          }
          .opacity(isShown ? 1 : 0)
          .animation(.smooth.delay(Double(offset) * 0.08), value: isShown)
        }
      }
    case .market:
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("You vs the market").font(.caption.weight(.bold)).foregroundStyle(Palette.buy)
          Spacer()
          Text("Example").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.82))
        }
        Text("Are you beating the S&P 500?").font(.headline)
        ZStack {
          MarketLine(points: [0.1, 0.18, 0.15, 0.3, 0.42, 0.38, 0.55, 0.62, 0.74, 0.82])
            .trim(from: 0, to: isShown ? 1 : 0)
            .stroke(Palette.buy, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
          MarketLine(points: [0.1, 0.14, 0.2, 0.24, 0.3, 0.33, 0.4, 0.44, 0.5, 0.56])
            .trim(from: 0, to: isShown ? 1 : 0)
            .stroke(.white.opacity(0.82), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [4, 4]))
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
