import Charts
import SwiftUI

/// "If you'd bought every dip": the past year with one habit, buying the same amount every time the stock fell a
/// chosen 5, 10 or 15 percent below its high, set against buying every month and buying it all a year ago. How many
/// dips and the picture are free; what each way would be worth today is Pro.
struct DipBacktestCard: View {
  var symbol: String
  var quote: Quote
  var isPro: Bool

  @AppStorage("dipBacktest.dip") private var dipSize = DipBacktest.Dip.ten.rawValue

  private var dip: DipBacktest.Dip { DipBacktest.Dip(rawValue: dipSize) ?? .ten }
  private var whole: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(0)) }
  private var signed: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)).sign(strategy: .always()) }

  var body: some View {
    if let test = DipBacktest(symbol: symbol, quote: quote, dip: dip) {
      VStack(alignment: .leading, spacing: 16) {
        HStack(alignment: .top, spacing: 12) {
          Image(systemName: "arrow.down.to.line")
            .font(.headline)
            .foregroundStyle(Palette.buy)
            .frame(width: 36, height: 36)
            .background(Palette.buy.opacity(0.14), in: .circle)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 3) {
            Text("If you'd bought every dip")
              .font(.headline)
            Text(headline(test))
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .fixedSize(horizontal: false, vertical: true)
          }
        }

        Picker("Dip size", selection: $dipSize) {
          ForEach(DipBacktest.Dip.allCases) { size in
            Text("\(size.rawValue.formatted(whole)) dip").tag(size.rawValue)
          }
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        chart(test)
          .frame(height: 150)

        VStack(spacing: 0) {
          row(String(localized: "Every \(dip.rawValue.formatted(whole)) dip"), detail: test.averagePrice.map { String(localized: "\(test.buys.count) buys, average \(quote.formatted($0))") },
              value: test.dipReturn, isHighlighted: true)
          Divider()
          row(String(localized: "Every month"), detail: String(localized: "The same amount on the first day of each month"), value: test.monthlyReturn)
          Divider()
          row(String(localized: "All at once, a year ago"), detail: nil, value: test.lumpReturn)
        }
        .proLocked(!isPro, message: "See what buying every dip would be worth today", feature: .odds)

        Text("Past prices, not a promise. Dips can keep falling.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
      .padding(18)
      .cardStyle()
      .sensoryFeedback(.selection, trigger: dipSize)
      .animation(.smooth, value: dipSize)
    }
  }

  private func headline(_ test: DipBacktest) -> String {
    let size = dip.rawValue.formatted(whole)
    switch test.buys.count {
    case 0: return String(localized: "In the past year \(symbol) never closed \(size) below its high, so there was no dip of that size to buy.")
    case 1: return String(localized: "Buying the same amount each time \(symbol) closed \(size) below its high: once in the past year.")
    default: return String(localized: "Buying the same amount each time \(symbol) closed \(size) below its high: \(test.buys.count) times in the past year.")
    }
  }

  private func row(_ title: String, detail: String?, value: Double?, isHighlighted: Bool = false) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.subheadline.weight(isHighlighted ? .semibold : .regular))
        if let detail {
          Text(detail)
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 8)
      Text(value.map { $0.formatted(signed) } ?? "–")
        .font((isHighlighted ? Font.title3 : .headline).bold().monospacedDigit())
        .foregroundStyle(value.map { $0 >= 0 ? Palette.gain : Palette.loss } ?? .primary)
        .lineLimit(1)
        .fixedSize()
    }
    .padding(.vertical, 10)
    .accessibilityElement(children: .combine)
  }

  private func chart(_ test: DipBacktest) -> some View {
    Chart {
      ForEach(Array(test.closes.enumerated()), id: \.offset) { index, close in
        LineMark(x: .value("Day", index), y: .value("Price", close))
          .foregroundStyle(.primary.opacity(0.75))
          .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
          .interpolationMethod(.monotone)
      }
      if let average = test.averagePrice {
        RuleMark(y: .value("Average", average))
          .foregroundStyle(Palette.buy)
          .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
          .annotation(position: .top, alignment: .leading, spacing: 2) {
            Text("Average buy \(quote.formatted(average))")
              .font(.caption2.bold())
              .foregroundStyle(Palette.buy)
          }
      }
      ForEach(test.buys) { buy in
        PointMark(x: .value("Day", buy.index), y: .value("Price", buy.price))
          .foregroundStyle(Palette.buy)
          .symbolSize(70)
      }
    }
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .chartYScale(domain: domain(test))
    .accessibilityElement()
    .accessibilityLabel("The past year of \(symbol) prices with a dot at every dip bought")
    .accessibilityValue(Text(headline(test)))
  }

  private func domain(_ test: DipBacktest) -> ClosedRange<Double> {
    let low = test.closes.min() ?? 0
    let high = test.closes.max() ?? 1
    let pad = (high - low) * 0.1
    return max(0, low - pad)...(high + pad)
  }
}
