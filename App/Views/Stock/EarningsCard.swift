import Charts
import SwiftUI

/// A stock's earnings: when they're due and what's expected for everyone, and for Pro the record of expected against
/// actual, how the price reacted, and what no other app works out: what that means for this person's own plan and money.
struct EarningsCard: View {
  var symbol: String
  var quote: Quote
  var holding: Holding?
  var history: EarningsHistory
  var isPro: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Earnings", subtitle: "Expected, actual, and what it means for you") {
        if !isPro { ProBadge() }
      }
      VStack(alignment: .leading, spacing: 16) {
        upcoming
        VStack(alignment: .leading, spacing: 16) {
          record
          stats
          personal
        }
        .proLocked(!isPro, message: "See how \(symbol) reacts to earnings, and what it means for your plan", feature: .earnings)
        Text("Past reactions don't predict the next one.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
      .padding(18)
      .cardStyle()
    }
  }

  @ViewBuilder
  private var upcoming: some View {
    if let next = history.next() {
      let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: next.date).day ?? 0
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 3) {
          Text("Next report")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
          Text(next.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
            .font(.title3.bold())
          Text(days == 0 ? "Today" : (days == 1 ? "Tomorrow" : "In \(days) days"))
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Palette.buy)
        }
        Spacer()
        if let estimate = next.estimate {
          VStack(alignment: .trailing, spacing: 3) {
            Text("Expected per share")
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
            Text(quote.formatted(estimate))
              .font(.title3.bold().monospacedDigit())
          }
        }
      }
      .accessibilityElement(children: .combine)
    }
  }

  private var record: some View {
    let quarters = Array(history.past.prefix(8).reversed())
    return VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 14) {
        legend(Color.secondary, "Expected")
        legend(Palette.buy, "Beat")
        legend(Palette.sell, "Missed")
      }
      Chart(quarters) { report in
        let label = report.date.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        if let estimate = report.estimate {
          PointMark(x: .value("Quarter", label), y: .value("Expected", estimate))
            .symbol(.circle)
            .symbolSize(70)
            .foregroundStyle(Color.secondary)
        }
        if let actual = report.actual {
          PointMark(x: .value("Quarter", label), y: .value("Actual", actual))
            .symbolSize(90)
            .foregroundStyle((report.surprise ?? 0) >= 0 ? Palette.buy : Palette.sell)
        }
      }
      .chartYScale(domain: .automatic(includesZero: false))
      .frame(height: 130)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Expected and actual earnings per share over the last \(quarters.count) quarters. Beat \(history.beats) of \(history.past.count).")
    }
  }

  private func legend(_ color: Color, _ title: LocalizedStringKey) -> some View {
    HStack(spacing: 5) {
      Circle().fill(color).frame(width: 8, height: 8)
      Text(title).font(.caption).foregroundStyle(Palette.secondaryText)
    }
  }

  private var stats: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
      MiniStat(title: "Beat", value: "\(history.beats) of \(history.past.count)")
      MiniStat(title: "Avg. surprise", value: history.averageSurprise?.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())) ?? "–",
               color: (history.averageSurprise ?? 0) >= 0 ? Palette.buy : Palette.sell)
      MiniStat(title: "Typical move", value: history.typicalMove(quote: quote).map { "±" + $0.formatted(.percent.precision(.fractionLength(1))) } ?? "–")
    }
  }

  @ViewBuilder
  private var personal: some View {
    let rows = personalRows
    if !rows.isEmpty {
      VStack(alignment: .leading, spacing: 10) {
        ForEach(rows, id: \.self) { row in
          HStack(alignment: .top, spacing: 10) {
            Image(systemName: "scope")
              .font(.footnote.weight(.semibold))
              .foregroundStyle(Palette.buy)
              .accessibilityHidden(true)
            Text(row)
              .font(.subheadline)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }
  }

  private var personalRows: [String] {
    var rows: [String] = []
    if let buy = holding?.buyZone, let reach = history.reach(of: buy.rule, quote: quote), (buy.distance(for: quote) ?? 0) > 0 {
      rows.append(reach.hits == 0 ? String(localized: "None of the last \(reach.total) reactions was big enough to reach your buy zone.")
                                  : String(localized: "\(reach.hits) of the last \(reach.total) reactions were big enough to reach your buy zone."))
    }
    if let sell = holding?.sellZone, let reach = history.reach(of: sell.rule, quote: quote), (sell.distance(for: quote) ?? 0) > 0 {
      rows.append(reach.hits == 0 ? String(localized: "None of the last \(reach.total) reactions was big enough to reach your sell zone.")
                                  : String(localized: "\(reach.hits) of the last \(reach.total) reactions were big enough to reach your sell zone."))
    }
    if let holding, holding.isOwned, let move = history.typicalMove(quote: quote) {
      let swing = holding.value(at: quote.price) * move
      rows.append(String(localized: "A typical reaction would move your position by about \(quote.formatted(swing))."))
    }
    return rows
  }
}

/// The whole portfolio's next two weeks of earnings.
struct EarningsOutlookCard: View {
  var outlook: EarningsOutlook
  var isPro: Bool
  var money: (Double) -> String

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Earnings Ahead", subtitle: "Your stocks reporting in the next two weeks") {
        if !isPro { ProBadge() }
      }
      VStack(spacing: 14) {
        ForEach(outlook.items) { item in
          NavigationLink(value: item.symbol) {
            HStack(spacing: 12) {
              TickerBadge(symbol: item.symbol, size: 38)
              VStack(alignment: .leading, spacing: 2) {
                Text(item.symbol).font(.headline)
                Text(item.report.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
              }
              Spacer()
              Text(item.weight, format: .percent.precision(.fractionLength(0)))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(Palette.secondaryText)
            }
            .contentShape(.rect)
          }
          .buttonStyle(.plain)
        }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
          MiniStat(title: "Of your portfolio", value: outlook.exposure.formatted(.percent.precision(.fractionLength(0))))
          MiniStat(title: "Typical swing", value: "±" + money(outlook.swing))
        }
        .proLocked(!isPro, message: "See how much of your money reports soon", feature: .earnings)
      }
      .padding(18)
      .cardStyle()
    }
  }
}
