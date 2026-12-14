import Charts
import SwiftUI

/// How far ahead of or behind the market the user was each month, as green and red bars. Above them, the way Stocks
/// shows the price over its chart, one month's exact numbers: the latest, or whichever bar the finger is on as it
/// touches and drags across them. The row keeps its height, so nothing jumps.
struct MonthByMonthChart: View {
  var months: [MarketMatchup.Month]
  /// The benchmark's short name, like "S&P 500".
  var marketName: String

  @State private var selectedDate: Date?

  private var selected: MarketMatchup.Month? {
    guard let selectedDate else { return nil }
    return months.first { Calendar.current.isDate($0.start, equalTo: selectedDate, toGranularity: .month) }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let shown = selected ?? months.last { readout(shown, isLatest: selected == nil) }
      chart
    }
  }

  private var chart: some View {
    Chart(months) { month in
      BarMark(x: .value("Month", month.start, unit: .month), y: .value("Gap", month.difference * 100))
        .foregroundStyle(month.difference >= 0 ? Palette.buy : Palette.sell)
        .opacity(selected == nil || selected?.id == month.id ? 1 : 0.35)
        .cornerRadius(3)
    }
    .chartXSelection(value: $selectedDate)
    .keepsHorizontalDrags()
    .chartXAxis {
      // A year or less: every month's letter. Longer periods: a few labelled years.
      if months.count > 14 {
        AxisMarks(values: .stride(by: .year)) { _ in
          AxisValueLabel(format: .dateTime.year(), centered: false)
        }
      } else {
        AxisMarks(values: .stride(by: .month)) { _ in
          AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
        }
      }
    }
    .chartYAxis {
      AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
        AxisGridLine()
        AxisValueLabel { if let points = value.as(Double.self) { Text("\(points, format: .number.precision(.fractionLength(0)))") } }
      }
    }
    .frame(height: 150)
    .animation(.snappy(duration: 0.2), value: selected?.id)
    .sensoryFeedback(.selection, trigger: selected?.id)
    .accessibilityChartDescriptor(MonthsDescriptor(months: months, name: marketName))
  }

  private func readout(_ month: MarketMatchup.Month, isLatest: Bool) -> some View {
    let percent = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
    let points = (month.difference * 100).formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))
    return VStack(alignment: .leading, spacing: 6) {
      Text(month.start, format: .dateTime.month(.wide).year())
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isLatest ? AnyShapeStyle(Palette.secondaryText) : AnyShapeStyle(.primary))
        .contentTransition(.opacity)
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        figure(Text("You"), Text(month.you, format: percent))
        figure(Text(verbatim: marketName), Text(month.market, format: percent))
        figure(Text(month.difference >= 0 ? "Ahead" : "Behind"), Text("\(points) pts"),
               tint: month.difference >= 0 ? Palette.buy : Palette.sell)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func figure(_ title: Text, _ value: Text, tint: Color? = nil) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      title
        .font(.caption.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
      value
        .font(.headline.monospacedDigit())
        .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .contentTransition(.numericText())
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
