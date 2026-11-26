import Charts
import SwiftUI

/// The next twelve months of dividends as amber bars, read the same way as the month-by-month comparison: above the
/// bars, one month's amount, the next paying month's or whichever bar the finger is on as it touches and drags across
/// them. The row keeps its height, so nothing jumps.
struct DividendMonthsChart: View {
  var months: [(month: Date, amount: Double)]
  var currency: String

  @State private var selectedDate: Date?

  private var selectedIndex: Int? {
    guard let selectedDate else { return nil }
    return months.firstIndex { Calendar.current.isDate($0.month, equalTo: selectedDate, toGranularity: .month) }
  }

  private func money(_ value: Double) -> String {
    value.formatted(.currency(code: currency).precision(.fractionLength(2)))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      // Untouched, it shows the next month that actually pays something.
      if let index = selectedIndex ?? months.firstIndex(where: { $0.amount > 0 }) ?? (months.isEmpty ? nil : 0) {
        readout(months[index], isDefault: selectedIndex == nil)
      }
      chart
    }
  }

  private func readout(_ item: (month: Date, amount: Double), isDefault: Bool) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(item.month, format: .dateTime.month(.wide).year())
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isDefault ? AnyShapeStyle(Palette.secondaryText) : AnyShapeStyle(.primary))
        .contentTransition(.opacity)
      Text(money(item.amount))
        .font(.title3.bold().monospacedDigit())
        .foregroundStyle(Palette.amberText)
        .contentTransition(.numericText())
    }
    .accessibilityElement(children: .combine)
  }

  private var chart: some View {
    Chart(Array(months.enumerated()), id: \.offset) { index, item in
      BarMark(x: .value("Month", item.month, unit: .month), y: .value("Income", item.amount))
        .foregroundStyle(Palette.amberText)
        .opacity(selectedIndex == nil || selectedIndex == index ? 1 : 0.35)
        .cornerRadius(4)
      if selectedIndex == index {
        RuleMark(x: .value("Month", item.month, unit: .month))
          .foregroundStyle(.primary.opacity(0.18))
          .lineStyle(StrokeStyle(lineWidth: 1))
          .zIndex(-1)
      }
    }
    .chartXSelection(value: $selectedDate)
    .keepsHorizontalDrags()
    .chartXAxis {
      AxisMarks(values: .stride(by: .month)) { _ in
        AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
      }
    }
    .chartYAxis {
      AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
        AxisGridLine()
        AxisValueLabel {
          if let amount = value.as(Double.self) {
            Text(amount, format: .currency(code: currency).precision(.fractionLength(0)))
          }
        }
      }
    }
    .frame(height: 150)
    .animation(.snappy(duration: 0.2), value: selectedIndex)
    .sensoryFeedback(.selection, trigger: selectedIndex)
    .accessibilityLabel("Expected dividend income for the next twelve months")
    .accessibilityValue(Text(months.map { "\($0.month.formatted(.dateTime.month(.wide))): \(money($0.amount))" }.joined(separator: ", ")))
  }
}
