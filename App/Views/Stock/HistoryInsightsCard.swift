import Charts
import SwiftUI

/// Two sections on a stock's page from its own past, loaded once: "Bouncing Back", how long it took to return to its
/// high after each big fall, and "Every December" (the current month), how it did in that month each year, with its
/// best and toughest months and weeks. Both charts read like the dividend chart: the number above updates as the finger
/// moves across the bars.
struct HistoryInsightsCard: View {
  var symbol: String
  @State private var insights: StockHistoryInsights?
  /// The month the year-by-year chart shows, the current one until another is picked.
  @State private var month: Int?

  var body: some View {
    // A stack, not a Group: a Group with nothing in it yet would drop the task that loads it.
    VStack(alignment: .leading, spacing: 28) {
      if let insights {
        if insights.averageDays != nil || insights.current != nil {
          VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Bouncing Back", subtitle: "After \(symbol)'s big falls") { EmptyView() }
            VStack(alignment: .leading, spacing: 12) {
              RecoveryChart(insights: insights)
              if let line = insights.recoveryLine(symbol: symbol) {
                Text(line)
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
                  .fixedSize(horizontal: false, vertical: true)
              }
              if let line = insights.currentLine(symbol: symbol) {
                Label(line, systemImage: "arrow.down.right")
                  .font(.subheadline.weight(.semibold))
                  .foregroundStyle(Palette.amberText)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
          }
          .transition(.opacity)
        }
        let shown = month ?? insights.month
        let name = Calendar.current.standaloneMonthSymbols[shown - 1]
        if insights.results(for: shown).count >= 3 {
          VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Every \(name)", subtitle: "Tap a month to see it year by year") { EmptyView() }
            VStack(alignment: .leading, spacing: 16) {
              MonthAveragesChart(averages: insights.monthAverages, selected: Binding(get: { shown }, set: { month = $0 }))
              Divider()
              SeasonChart(results: insights.results(for: shown))
                .id(shown)
              if let line = insights.seasonLine(symbol: symbol, month: shown) {
                Text(line)
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
            facts(insights)
            Text("Past prices, not a promise.")
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
          .transition(.opacity)
        }
      }
    }
    .task(id: symbol) {
      let loaded = await LongHistory.insights(for: symbol)
      withAnimation(.smooth) { insights = loaded }
    }
  }

  /// Four numbers that update with every new week of prices.
  @ViewBuilder
  private func facts(_ insights: StockHistoryInsights) -> some View {
    let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
    TileGrid {
      if let best = insights.bestMonth {
        StatTile(title: "Best month on average", value: StockHistoryInsights.shortMonth(best.month), systemImage: "sun.max.fill",
                 tint: Palette.amber, detail: best.average.formatted(signed), detailTint: best.average >= 0 ? Palette.gain : Palette.loss)
      }
      if let toughest = insights.toughestMonth {
        StatTile(title: "Toughest month on average", value: StockHistoryInsights.shortMonth(toughest.month), systemImage: "cloud.rain.fill",
                 tint: Palette.loss, detail: toughest.average.formatted(signed), detailTint: toughest.average >= 0 ? Palette.gain : Palette.loss)
      }
      if let week = insights.bestWeek {
        StatTile(title: "Best week", value: week.change.formatted(signed), systemImage: "arrow.up.right", tint: Palette.gain,
                 detail: week.date.formatted(.dateTime.month(.abbreviated).year()))
      }
      if let week = insights.worstWeek {
        StatTile(title: "Toughest week", value: week.change.formatted(signed), systemImage: "arrow.down.right", tint: Palette.loss,
                 detail: week.date.formatted(.dateTime.month(.abbreviated).year()))
      }
    }
  }
}

/// Each big fall as a bar as tall as the time it took to get back, the average as a dashed line. Above the chart, the
/// average, or the fall under the finger.
struct RecoveryChart: View {
  var insights: StockHistoryInsights
  @State private var selected: String?

  private func label(_ recovery: StockHistoryInsights.Recovery) -> String {
    recovery.start.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
  }

  private var selectedRecovery: StockHistoryInsights.Recovery? {
    selected.flatMap { name in insights.recoveries.first { label($0) == name } }
  }

  private static let nowLabel = String(localized: "Now")

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      readout
      Chart {
        ForEach(insights.recoveries) { recovery in
          BarMark(x: .value("Fall", label(recovery)), y: .value("Days", recovery.days))
            .foregroundStyle(Palette.buy)
            .opacity(selected == nil || selected == label(recovery) ? 1 : 0.35)
            .cornerRadius(4)
        }
        // The fall it's in right now, in amber: how long it's lasted so far.
        if let current = insights.current {
          BarMark(x: .value("Fall", Self.nowLabel), y: .value("Days", current.days))
            .foregroundStyle(Palette.amber)
            .opacity(selected == nil || selected == Self.nowLabel ? 1 : 0.35)
            .cornerRadius(4)
        }
        if let average = insights.averageDays {
          RuleMark(y: .value("Average", average))
            .foregroundStyle(Palette.amber)
            .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
        }
      }
      .chartXSelection(value: $selected)
      .keepsHorizontalDrags()
      .chartYAxis {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
          AxisGridLine()
          AxisValueLabel {
            if let days = value.as(Int.self) { Text(days == 0 ? "0" : StockHistoryInsights.duration(days: days)) }
          }
        }
      }
      .frame(height: 150)
      .animation(.snappy(duration: 0.2), value: selected)
      .sensoryFeedback(.selection, trigger: selected)
      .accessibilityLabel("Time back to the high after each fall")
      .accessibilityValue(Text(insights.recoveries.map { "\(label($0)): \(StockHistoryInsights.duration(days: $0.days))" }.joined(separator: ", ")))
    }
  }

  private var readout: some View {
    VStack(alignment: .leading, spacing: 2) {
      Group {
        if selected == Self.nowLabel, let current = insights.current {
          Text("Right now · \(abs(current.belowHigh).formatted(.percent.precision(.fractionLength(0)))) below its high")
            .foregroundStyle(.primary)
        } else if let recovery = selectedRecovery {
          Text("\(recovery.start.formatted(.dateTime.month(.wide).year())) · fell \(abs(recovery.deepest).formatted(.percent.precision(.fractionLength(0))))")
            .foregroundStyle(.primary)
        } else {
          Text("Back at its high, on average").foregroundStyle(Palette.secondaryText)
        }
      }
      .font(.subheadline.weight(.semibold))
      let isNow = selected == Self.nowLabel && insights.current != nil
      Text(isNow ? String(localized: "\(StockHistoryInsights.duration(days: insights.current?.days ?? 0)) so far")
                 : StockHistoryInsights.duration(days: selectedRecovery?.days ?? insights.averageDays ?? 0))
        .font(.title3.bold().monospacedDigit())
        .foregroundStyle(isNow ? Palette.amberText : Palette.buy)
        .contentTransition(.numericText())
    }
    .accessibilityElement(children: .combine)
  }
}

/// One month in each past year, green above the zero line and red below, with a percentage axis. Above the chart, the
/// average, or the year under the finger.
struct SeasonChart: View {
  var results: [StockHistoryInsights.MonthResult]
  @State private var selected: String?

  private var signed: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)).sign(strategy: .always()) }
  private var average: Double { results.isEmpty ? 0 : results.map(\.change).reduce(0, +) / Double(results.count) }
  private var selectedResult: StockHistoryInsights.MonthResult? { selected.flatMap { name in results.first { String($0.year) == name } } }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      let value = selectedResult?.change ?? average
      VStack(alignment: .leading, spacing: 2) {
        Group {
          if let result = selectedResult {
            Text(result.date, format: .dateTime.month(.wide).year()).foregroundStyle(.primary)
          } else {
            Text("On average").foregroundStyle(Palette.secondaryText)
          }
        }
        .font(.subheadline.weight(.semibold))
        Text(value, format: signed)
          .font(.title3.bold().monospacedDigit())
          .foregroundStyle(value >= 0 ? Palette.gain : Palette.loss)
          .contentTransition(.numericText())
      }
      .accessibilityElement(children: .combine)
      Chart {
        ForEach(results) { result in
          BarMark(x: .value("Year", String(result.year)), y: .value("Change", result.change))
            .foregroundStyle(result.change >= 0 ? Palette.gain : Palette.loss)
            .opacity(selected == nil || selected == String(result.year) ? 1 : 0.35)
            .cornerRadius(4)
        }
        RuleMark(y: .value("Zero", 0))
          .foregroundStyle(.primary.opacity(0.35))
          .lineStyle(StrokeStyle(lineWidth: 1))
      }
      .chartXSelection(value: $selected)
      .keepsHorizontalDrags()
      .chartYAxis {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
          AxisGridLine()
          AxisValueLabel {
            if let change = value.as(Double.self) { Text(change, format: .percent.precision(.fractionLength(0))) }
          }
        }
      }
      .frame(height: 150)
      .animation(.snappy(duration: 0.2), value: selected)
      .sensoryFeedback(.selection, trigger: selected)
      .accessibilityLabel("Year by year")
      .accessibilityValue(Text(results.map { "\($0.year): \($0.change.formatted(signed))" }.joined(separator: ", ")))
    }
  }
}


/// All twelve months' average move as small bars, the picked month lit, the rest quiet. Touching or dragging across it
/// picks the month the year-by-year chart below shows.
struct MonthAveragesChart: View {
  var averages: [Int: Double]
  @Binding var selected: Int
  @State private var touched: String?
  /// The month under the pointer on Mac: only a preview, gone as soon as the pointer leaves.
  @State private var hovered: Int?
  private func month(named label: String?) -> Int? { label.flatMap { label in (1...12).first { name($0) == label } } }

  private func short(_ month: Int) -> String { Calendar.current.veryShortStandaloneMonthSymbols[month - 1] }
  private func name(_ month: Int) -> String { Calendar.current.shortStandaloneMonthSymbols[month - 1] }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Average move by month")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
      Chart {
        ForEach(1...12, id: \.self) { month in
          let value = averages[month] ?? 0
          BarMark(x: .value("Month", name(month)), y: .value("Average", value))
            .foregroundStyle(value >= 0 ? Palette.gain : Palette.loss)
            .opacity(month == selected ? 1 : month == hovered ? 0.6 : 0.3)
            .cornerRadius(3)
        }
        RuleMark(y: .value("Zero", 0))
          .foregroundStyle(.primary.opacity(0.35))
          .lineStyle(StrokeStyle(lineWidth: 1))
      }
      #if os(macOS)
      // On Mac, hovering only previews a month and clicking picks it, so the chart never sticks to where the pointer was.
      .chartOverlay { proxy in
        GeometryReader { geometry in
          let origin = proxy.plotFrame.map { geometry[$0].origin } ?? .zero
          Rectangle().fill(.clear).contentShape(.rect)
            .onContinuousHover { phase in
              switch phase {
              case .active(let location):
                let month = month(named: proxy.value(atX: location.x - origin.x, as: String.self))
                if month != hovered { withAnimation(.smooth(duration: 0.18)) { hovered = month } }
              case .ended:
                withAnimation(.smooth(duration: 0.25)) { hovered = nil }
              }
            }
            .onTapGesture { location in
              if let month = month(named: proxy.value(atX: location.x - origin.x, as: String.self)) {
                withAnimation(.smooth(duration: 0.25)) { selected = month }
              }
            }
        }
      }
      #else
      .chartXSelection(value: $touched)
      .keepsHorizontalDrags()
      #endif
      .chartXAxis {
        AxisMarks { value in
          AxisValueLabel {
            if let label = value.as(String.self), let month = (1...12).first(where: { name($0) == label }) {
              Text(short(month))
                .fontWeight(month == selected ? .bold : .regular)
            }
          }
        }
      }
      .chartYAxis(.hidden)
      .frame(height: 90)
      .onChange(of: touched) { _, label in
        guard let month = month(named: label) else { return }
        withAnimation(.snappy(duration: 0.2)) { selected = month }
      }
      .sensoryFeedback(.selection, trigger: selected)
      .accessibilityElement()
      .accessibilityLabel("Average move by month")
      .accessibilityValue(Text((1...12).map { "\(name($0)): \((averages[$0] ?? 0).formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))" }.joined(separator: ", ")))
      .accessibilityAdjustableAction { direction in
        selected = direction == .increment ? min(12, selected + 1) : max(1, selected - 1)
      }
    }
  }
}
