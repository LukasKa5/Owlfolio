import Charts
import SwiftUI

/// "If you'd bought every dip": the past year with one habit, buying the same amount every time the stock fell a chosen
/// percentage below its high, set against buying every month and buying it all a year ago.
///
/// One card, read like a sentence: the habit ("Buy whenever NVDA falls 10%") with its slider, the year with a green dot
/// at every buy, then the three ways to buy as a race of bars with the verdict in words above them. Every row is drawn
/// the same way, so only the winner stands out. The slider moves a local value, so the dots and bars follow the thumb
/// live, and saves only when let go. The habit and the picture are free; the results are Pro.
struct DipBacktestCard: View {
  var symbol: String
  var quote: Quote
  var isPro: Bool

  /// The dip size people choose, any whole percentage from 2 to 40, remembered when they let go of the slider.
  @AppStorage("dipBacktest.dip") private var savedDip = 0.10
  @State private var dragging: Double?

  private var current: Double { dragging ?? savedDip }
  private var whole: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(0)) }

  var body: some View {
    // A year of closes, worked through in well under a millisecond, so it's simply recalculated as the thumb moves.
    if let test = DipBacktest(symbol: symbol, quote: quote, dip: current) {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "If You'd Bought Every Dip", subtitle: "The past year, one habit") {
          InfoButton(topic: .dipBacktest)
        }
        VStack(alignment: .leading, spacing: 22) {
          habit
          DipBuysChart(test: test, quote: quote)
          StrategyRace(test: test, dip: current)
            .proLocked(!isPro, message: "See what buying every dip would be worth today", feature: .backtest)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .sensoryFeedback(.selection, trigger: current)

        Text("Past prices, not a promise. Dips can keep falling.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
    }
  }

  /// The habit in words with its number large, then the slider, its ends saying what each side means.
  private var habit: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Buy whenever \(symbol) falls")
          .font(.headline)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        Text(current.formatted(whole))
          .font(.title.bold().monospacedDigit())
          .foregroundStyle(Palette.buy)
          .contentTransition(.numericText(value: current))
          .animation(.snappy(duration: 0.15), value: current)
      }
      .accessibilityHidden(true)
      // Whole percents through the binding rather than `step:`, which would draw a row of tick marks under the bar.
      Slider(value: Binding { current } set: { dragging = ($0 * 100).rounded() / 100 }, in: DipBacktest.range) {
        Text("Dip size")
      } onEditingChanged: { editing in
        guard !editing, let dragging else { return }
        savedDip = dragging
        self.dragging = nil
      }
      .tint(Palette.buy)
      .accessibilityValue(Text("Buy after a fall of \(current.formatted(whole))"))
      HStack {
        Text("Small dips, often")
        Spacer()
        Text("Big crashes, rarely")
      }
      .font(.caption)
      .foregroundStyle(Palette.secondaryText)
      .accessibilityHidden(true)
    }
  }
}

/// The three ways to buy as bars from one zero line, drawn alike so only the winner, in green, stands out, with the
/// verdict in one sentence above them.
private struct StrategyRace: View {
  var test: DipBacktest
  var dip: Double

  private struct Entry: Identifiable {
    var id: Int
    var title: String
    var detail: String
    var value: Double?
  }

  private var whole: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(0)) }
  private var signed: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)).sign(strategy: .always()) }

  private var entries: [Entry] {
    [Entry(id: 0, title: String(localized: "Every \(dip.formatted(whole)) dip"),
           detail: test.buys.isEmpty ? String(localized: "No dip that size this year")
             : (test.buys.count == 1 ? String(localized: "1 buy") : String(localized: "\(test.buys.count) buys")),
           value: test.dipReturn),
     Entry(id: 1, title: String(localized: "Every month"), detail: String(localized: "12 buys, one a month"), value: test.monthlyReturn),
     Entry(id: 2, title: String(localized: "All at once"), detail: String(localized: "One buy, a year ago"), value: test.lumpReturn)]
  }

  /// Who won, in words: the habit against buying every month, the fair comparison of two ways of adding money.
  private var verdict: (text: String, isWin: Bool) {
    guard let dips = test.dipReturn else {
      return (String(localized: "\(test.symbol) never fell \(dip.formatted(whole)) this year. Try a smaller dip."), false)
    }
    guard let monthly = test.monthlyReturn else { return (String(localized: "Buying the dips made \(dips.formatted(signed))."), dips >= 0) }
    let gap = abs(dips - monthly) * 100
    let points = gap.formatted(.number.precision(.fractionLength(1)))
    if dips >= monthly {
      return (String(localized: "Buying the dips beat buying every month by \(points) points."), true)
    }
    return (String(localized: "Buying every month did better, by \(points) points. Patience didn't pay this year."), false)
  }

  var body: some View {
    let values = entries.compactMap(\.value)
    let best = values.max()
    let low = min(0, values.min() ?? 0)
    let high = max(0, values.max() ?? 0)
    let span = max(high - low, 0.0001)
    VStack(alignment: .leading, spacing: 16) {
      let verdict = verdict
      Label {
        Text(verdict.text)
          .fixedSize(horizontal: false, vertical: true)
      } icon: {
        Image(systemName: verdict.isWin ? "checkmark.seal.fill" : "info.circle.fill")
          .foregroundStyle(verdict.isWin ? Palette.buy : Palette.secondaryText)
      }
      .font(.subheadline.weight(.semibold))
      .contentTransition(.opacity)

      VStack(spacing: 14) {
        ForEach(entries) { entry in
          let isBest = entry.value != nil && entry.value == best
          VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
              Text(entry.title)
                .font(.subheadline.weight(.semibold))
              if isBest {
                Text("Best")
                  .font(.caption2.weight(.bold))
                  .foregroundStyle(Palette.buy)
                  .padding(.horizontal, 7)
                  .padding(.vertical, 2)
                  .background(Palette.buy.opacity(0.14), in: .capsule)
              }
              Spacer(minLength: 8)
              Text(entry.value.map { $0.formatted(signed) } ?? "–")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(entry.value.map { $0 >= 0 ? Palette.gain : Palette.loss } ?? Palette.secondaryText)
                .contentTransition(.numericText())
            }
            // From one shared zero line, so a loss reaches left and a gain right, all on the same scale.
            GeometryReader { geometry in
              let zero = geometry.size.width * (0 - low) / span
              let value = entry.value ?? 0
              let width = max(entry.value == nil ? 0 : 4, geometry.size.width * abs(value) / span)
              ZStack(alignment: .leading) {
                Capsule().fill(.quaternary.opacity(0.6))
                Capsule()
                  .fill(isBest ? AnyShapeStyle(Palette.buy) : value < 0 ? AnyShapeStyle(Palette.loss.opacity(0.75)) : AnyShapeStyle(Color.secondary.opacity(0.45)))
                  .frame(width: width)
                  .offset(x: value < 0 ? zero - width : zero)
              }
            }
            .frame(height: 10)
            .animation(.snappy(duration: 0.2), value: entry.value)
            Text(entry.detail)
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
          .accessibilityElement(children: .combine)
        }
      }
    }
  }
}

/// The year's closes with a dot at every dip buy. Above the chart, how often and at what average price, or the buy
/// under the finger.
private struct DipBuysChart: View {
  var test: DipBacktest
  var quote: Quote
  @State private var selectedDate: Date?

  private var points: [(date: Date, close: Double)] {
    guard test.dates.count == test.closes.count else { return [] }
    return Array(zip(test.dates, test.closes))
  }

  /// The buy nearest the finger, when the finger is close to one.
  private var selectedBuy: DipBacktest.Buy? {
    guard let selectedDate else { return nil }
    let nearest = test.buys.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    guard let nearest, abs(nearest.date.timeIntervalSince(selectedDate)) < 10 * 86_400 else { return nil }
    return nearest
  }

  private var domain: ClosedRange<Double> {
    let low = test.closes.min() ?? 0
    let high = test.closes.max() ?? 1
    let pad = max((high - low) * 0.08, high * 0.01)
    return (low - pad)...(high + pad)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      readout
      Chart {
        ForEach(points, id: \.date) { point in
          // The price in a quiet grey, so the buys, in green, are what the eye finds.
          LineMark(x: .value("Date", point.date), y: .value("Price", point.close))
            .foregroundStyle(Color.secondary.opacity(0.7))
            .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            .interpolationMethod(.monotone)
        }
        // The average price paid, as a soft dashed level across the year.
        if let average = test.averagePrice {
          RuleMark(y: .value("Average", average))
            .foregroundStyle(Palette.buy.opacity(0.5))
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        ForEach(test.buys) { buy in
          let isSelected = selectedBuy?.id == buy.id
          // Solid dots with a soft glow of their own colour: they read on white and in dark mode alike.
          PointMark(x: .value("Date", buy.date), y: .value("Price", buy.price))
            .symbol {
              Circle()
                .fill(Palette.buy)
                .frame(width: isSelected ? 12 : 8, height: isSelected ? 12 : 8)
                .background { Circle().fill(Palette.buy.opacity(0.22)).frame(width: isSelected ? 26 : 18, height: isSelected ? 26 : 18) }
            }
        }
      }
      .chartYScale(domain: domain)
      .chartXSelection(value: $selectedDate)
      .keepsHorizontalDrags()
      .chartXAxis {
        AxisMarks(values: .stride(by: .month, count: 3)) { _ in
          AxisValueLabel(format: .dateTime.month(.abbreviated))
        }
      }
      .chartYAxis {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
          AxisGridLine()
          AxisValueLabel {
            if let price = value.as(Double.self) { Text(quote.formatted(price)) }
          }
        }
      }
      .frame(height: 150)
      .sensoryFeedback(.selection, trigger: selectedBuy?.id)
      .accessibilityLabel("The past year of \(test.symbol) prices with a dot at every dip bought")
      .accessibilityValue(Text(summary))
    }
  }

  private var summary: String {
    let size = test.dip.formatted(.percent.precision(.fractionLength(0)))
    guard let average = test.averagePrice else {
      return String(localized: "\(test.symbol) never closed \(size) below its high in the past year.")
    }
    return String(localized: "Bought \(test.buys.count)× at an average of \(quote.formatted(average)).")
  }

  private var readout: some View {
    VStack(alignment: .leading, spacing: 2) {
      Group {
        if let buy = selectedBuy {
          Text(buy.date, format: .dateTime.day().month(.wide).year()).foregroundStyle(.primary)
        } else if test.buys.isEmpty {
          Text("No dip that size this year").foregroundStyle(Palette.secondaryText)
        } else {
          Text(test.buys.count == 1 ? "Bought once, at" : "Bought \(test.buys.count) times, on average at").foregroundStyle(Palette.secondaryText)
        }
      }
      .font(.subheadline.weight(.semibold))
      Text(selectedBuy.map { quote.formatted($0.price) } ?? test.averagePrice.map { quote.formatted($0) } ?? "–")
        .font(.title3.bold().monospacedDigit())
        .foregroundStyle(Palette.buy)
        .contentTransition(.numericText())
    }
    .accessibilityElement(children: .combine)
    .animation(.snappy(duration: 0.2), value: selectedBuy?.id)
  }
}
