import SwiftUI

/// "If you'd bought every dip": the past year with one habit, buying the same amount every time the stock fell a
/// percentage people choose below its high, set against buying every month and buying it all a year ago. How many
/// dips and the picture are free; what each way would be worth today is Pro.
///
/// On the app's navy chart card, like every other main chart: the year in white and each buy a mint pin standing on
/// it, so even dips close together each stay visible. Nothing crosses the line: the average paid sits in three figures
/// under the chart, next to the number of buys and today's price, the way Home's card shows its figures. The slider
/// moves a local value and is saved only when let go; the price line doesn't change with it and isn't redrawn, so
/// dragging stays smooth.
struct DipBacktestCard: View {
  var symbol: String
  var quote: Quote
  var isPro: Bool

  /// The dip size people choose, any whole percentage from 2 to 40, remembered when they let go of the slider.
  @AppStorage("dipBacktest.dip") private var savedDip = 0.10
  @State private var dip: Double?

  private var current: Double { dip ?? savedDip }
  private var whole: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(0)) }
  private var signed: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)).sign(strategy: .always()) }

  var body: some View {
    // A year of closes, worked through in well under a millisecond, so it's simply recalculated with the slider.
    if let test = DipBacktest(symbol: symbol, quote: quote, dip: current) {
      card(test)
    }
  }

  /// Answer first: what buying every dip earned, in one big number; then the year with its buys; the dip size as four
  /// choices; and the three ways to buy as bars racing each other, the winner lit.
  private func card(_ test: DipBacktest) -> some View {
    // The title above the card, like every other section on the stock's page.
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "If You'd Bought Every Dip", subtitle: "The past year, one habit") {
        InfoButton(topic: .dipBacktest)
      }
      cardBody(test)
    }
  }

  private func cardBody(_ test: DipBacktest) -> some View {
    VStack(alignment: .leading, spacing: 18) {

      VStack(alignment: .leading, spacing: 4) {
        Text(test.dipReturn.map { $0.formatted(signed) } ?? "–")
          .heroNumber()
          .foregroundStyle(test.dipReturn.map { $0 >= 0 ? Palette.gain : Palette.loss } ?? .white)
          .contentTransition(.numericText())
          .proLocked(!isPro, message: "See what buying every dip would be worth today", feature: .backtest, prompt: false)
        Text(summary(test))
          .font(.subheadline)
          .foregroundStyle(.white.opacity(0.75))
          .fixedSize(horizontal: false, vertical: true)
      }

      DipBacktestChart(closes: test.closes, buys: test.buys)
        .frame(height: 150)
        .accessibilityElement()
        .accessibilityLabel("The past year of \(symbol) prices with a pin at every dip bought")
        .accessibilityValue(Text(summary(test)))

      slider

      race(test)
        .proLocked(!isPro, message: "See what buying every dip would be worth today", feature: .backtest)

      Text("Past prices, not a promise. Dips can keep falling.")
        .font(.caption)
        .foregroundStyle(.white.opacity(0.65))
    }
    .padding(20)
    .heroCardStyle()
    .sensoryFeedback(.selection, trigger: current)
    .animation(.snappy, value: current)
  }

  /// The dip size, any whole percentage from 2 to 40, on a slider: moved freely, saved when let go.
  private var slider: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text("Dip size")
          .font(.subheadline.weight(.semibold))
        Spacer()
        Text("Buy every \(current.formatted(whole)) fall")
          .font(.subheadline.weight(.semibold).monospacedDigit())
          .foregroundStyle(Palette.buy)
      }
      .accessibilityHidden(true)
      // Whole percents through the binding rather than `step:`, which draws a row of tick marks under the bar.
      Slider(value: Binding { current } set: { dip = ($0 * 100).rounded() / 100 }, in: DipBacktest.range) {
        Text("Dip size")
      } minimumValueLabel: {
        Text(DipBacktest.range.lowerBound.formatted(whole))
      } maximumValueLabel: {
        Text(DipBacktest.range.upperBound.formatted(whole))
      } onEditingChanged: { editing in
        if !editing, let dip { savedDip = dip }
      }
      .labelsHidden()
      .tint(Palette.buy)
      .font(.caption)
      .foregroundStyle(.white.opacity(0.65))
      .accessibilityValue(Text(current.formatted(whole)))
    }
  }

  /// The three ways to buy as bars from one baseline, longest for the best result, the winner in mint.
  private func race(_ test: DipBacktest) -> some View {
    let entries: [(String, Double?)] = [
      (String(localized: "Every \(current.formatted(whole)) dip"), test.dipReturn),
      (String(localized: "Every month"), test.monthlyReturn),
      (String(localized: "All at once, a year ago"), test.lumpReturn),
    ]
    let best = entries.compactMap(\.1).max() ?? 0
    let scale = max(entries.compactMap { $0.1.map(abs) }.max() ?? 0.01, 0.01)
    return VStack(alignment: .leading, spacing: 12) {
      ForEach(entries, id: \.0) { title, value in
        let isBest = value != nil && value == best
        VStack(alignment: .leading, spacing: 5) {
          HStack {
            Text(title)
              .font(.subheadline.weight(isBest ? .semibold : .regular))
            Spacer()
            Text(value.map { $0.formatted(signed) } ?? "–")
              .font(.subheadline.weight(.bold).monospacedDigit())
              .foregroundStyle(value.map { $0 >= 0 ? Palette.gain : Palette.loss } ?? .white)
              .contentTransition(.numericText())
          }
          GeometryReader { geometry in
            Capsule()
              .fill(isBest ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(.white.opacity(0.25)))
              .frame(width: max(6, geometry.size.width * abs(value ?? 0) / scale))
          }
          .frame(height: 8)
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  private func summary(_ test: DipBacktest) -> String {
    let size = current.formatted(whole)
    switch test.buys.count {
    case 0: return String(localized: "\(symbol) never closed \(size) below its high in the past year: no dip of that size to buy.")
    default:
      let average = test.averagePrice.map { quote.formatted($0) } ?? "–"
      return String(localized: "Buying the same amount each time \(symbol) closed \(size) below its high: \(test.buys.count)× in the past year, average \(average).")
    }
  }
}

/// The year's price line with a mint dot on the line at each dip buy, ringed in navy so dots that land close together
/// still read one by one. Drawn with a Canvas, not Swift Charts, so the pins follow the
/// slider without re-laying out hundreds of marks.
private struct DipBacktestChart: View {
  var closes: [Double]
  var buys: [DipBacktest.Buy]

  private var domain: ClosedRange<Double> {
    let low = closes.min() ?? 0
    let high = closes.max() ?? 1
    let pad = max((high - low) * 0.12, high * 0.01)
    return (low - pad)...(high + pad)
  }

  var body: some View {
    let domain = domain
    ZStack {
      PriceLine(closes: closes, domain: domain)
        .equatable()
      Canvas { context, size in
        let span = domain.upperBound - domain.lowerBound
        let count = CGFloat(max(1, closes.count - 1))
        for buy in buys {
          let center = CGPoint(x: size.width * CGFloat(buy.index) / count,
                               y: size.height * (1 - CGFloat((buy.price - domain.lowerBound) / span)))
          context.fill(Path(ellipseIn: CGRect(x: center.x - 7, y: center.y - 7, width: 14, height: 14)), with: .color(Brand.nightMiddle))
          context.fill(Path(ellipseIn: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)), with: .color(Palette.buy))
        }
      }
    }
  }
}

/// The year's closes, white with a soft fill under them; equatable, so it isn't redrawn while the slider moves.
private struct PriceLine: View, Equatable {
  var closes: [Double]
  var domain: ClosedRange<Double>

  var body: some View {
    Canvas { context, size in
      guard closes.count > 1 else { return }
      let span = domain.upperBound - domain.lowerBound
      var line = Path()
      for (index, close) in closes.enumerated() {
        let point = CGPoint(x: size.width * CGFloat(index) / CGFloat(closes.count - 1),
                            y: size.height * (1 - CGFloat((close - domain.lowerBound) / span)))
        index == 0 ? line.move(to: point) : line.addLine(to: point)
      }
      var area = line
      area.addLine(to: CGPoint(x: size.width, y: size.height))
      area.addLine(to: CGPoint(x: 0, y: size.height))
      area.closeSubpath()
      context.fill(area, with: .linearGradient(Gradient(colors: [.white.opacity(0.16), .white.opacity(0)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      context.stroke(line, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
  }
}
