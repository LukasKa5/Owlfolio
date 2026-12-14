import Charts
import SwiftUI

/// A 0–100 ring with the score in the middle.
struct ConvictionGauge: View {
  var score: Int
  var diameter: CGFloat = 86

  private var color: Color {
    switch score {
    case 55...: Palette.buy
    case 45..<55: .secondary
    default: Palette.sell
    }
  }

  var body: some View {
    ZStack {
      Circle().stroke(.quaternary, lineWidth: diameter * 0.1)
      Circle()
        .trim(from: 0, to: max(0.02, Double(score) / 100))
        .stroke(color, style: StrokeStyle(lineWidth: diameter * 0.1, lineCap: .round))
        .rotationEffect(.degrees(-90))
      VStack(spacing: 0) {
        Text("\(score)")
          .font(.system(size: diameter * 0.32, weight: .heavy, design: .rounded))
          .monospacedDigit()
        if diameter > 60 {
          Text("/ 100")
            .font(.system(size: diameter * 0.12, weight: .bold, design: .rounded))
            .foregroundStyle(Palette.secondaryText)
        }
      }
    }
    .frame(width: diameter, height: diameter)
    .animation(.smooth, value: score)
    .accessibilityElement()
    .accessibilityLabel("Crowd conviction")
    .accessibilityValue("\(score) out of 100")
  }
}

/// A stock trading inside the crowd's buy zone.
struct RadarCard: View {
  var item: RadarItem

  private func format(_ value: Double) -> String {
    value.formatted(.currency(code: item.currency).precision(.fractionLength(2)))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        TickerBadge(symbol: item.symbol, size: 38)
        VStack(alignment: .leading, spacing: 1) {
          Text(item.symbol).font(.headline)
          Text(item.name.isEmpty ? (CompanyDirectory.name(for: item.symbol) ?? format(item.price)) : item.name.companyShortName)
            .lineLimit(1)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer()
        ConvictionGauge(score: item.conviction, diameter: 42)
      }
      VStack(alignment: .leading, spacing: 4) {
        Label(item.buyZone.contains(item.price) ? "In the crowd's buy zone" : "Just above the buy zone", systemImage: "scope")
          .font(.caption.weight(.semibold))
          .foregroundStyle(Palette.buy)
        Text("Now \(format(item.price)) · zone \(format(item.buyZone.lowerBound))–\(format(item.buyZone.upperBound))")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
          .lineLimit(1)
          .dipwiseScale(0.8)
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardStyle(cornerRadius: 22)
    .accessibilityElement(children: .combine)
  }
}

/// One anonymous action from the flock.
struct FeedRow: View {
  var event: FlockEvent
  var showsSymbol = true

  private var tint: Color {
    event.entry.kind.side.color
  }

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: event.systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tint)
        .frame(width: 34, height: 34)
        .background(tint.opacity(0.14), in: .circle)
      VStack(alignment: .leading, spacing: 2) {
        if showsSymbol {
          Text(event.symbol).font(.subheadline.weight(.bold))
        }
        Text(event.text { $0.formatted(.number.precision(.fractionLength(2))) })
          .font(.subheadline)
          .foregroundStyle(showsSymbol ? .secondary : .primary)
          .lineLimit(2)
      }
      Spacer(minLength: 6)
      Text(event.date, format: .relative(presentation: .numeric, unitsStyle: .narrow))
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .accessibilityElement(children: .combine)
  }
}

/// Where investors are waiting to act, as a price ladder anyone can read: one row per price step, highest at the top
/// like a chart, a green bar for how many want to buy there and a red one for how many want to sell, today's price as a
/// line through the middle, and the person's own levels marked "You".
struct AlertLadder: View {
  var report: FlockReport
  var userLevels: [Double] = []
  var format: (Double) -> String

  struct Step: Identifiable {
    var offset: Double
    var buy: Int
    var sell: Int
    var id: Double { offset }
  }

  /// 5% steps from 30% under today's price to 30% over, trimmed to the rows that have something at either end.
  private var steps: [Step] {
    let bins = report.bins
    var steps: [Step] = stride(from: 0, to: bins.count, by: 2).map { index in
      let pair = bins[index..<min(index + 2, bins.count)]
      return Step(offset: pair.first?.lowerOffset ?? 0, buy: pair.map(\.buyCount).reduce(0, +), sell: pair.map(\.sellCount).reduce(0, +))
    }
    while let first = steps.first, first.buy + first.sell == 0, first.offset < -0.06 { steps.removeFirst() }
    while let last = steps.last, last.buy + last.sell == 0, last.offset > 0.01 { steps.removeLast() }
    return steps.reversed()
  }

  private var biggest: Int { max(1, steps.map { max($0.buy, $0.sell) }.max() ?? 1) }

  private func price(_ step: Step) -> Double { report.currentPrice * (1 + step.offset + 0.025) }

  private func holdsUser(_ step: Step) -> Bool {
    userLevels.contains { level in
      let offset = level / report.currentPrice - 1
      return offset >= step.offset && offset < step.offset + 0.05
    }
  }

  /// Read top to bottom like a price chart: above today's price, where people wait to sell; then today; then below,
  /// where they wait to buy. Each row says how far from today it is, and how many people wait there.
  var body: some View {
    let above = steps.filter { $0.offset >= 0.001 }
    let below = steps.filter { $0.offset < -0.001 }
    let atNow = steps.filter { abs($0.offset) < 0.001 }
    VStack(alignment: .leading, spacing: 6) {
      if !above.isEmpty {
        sideTitle("Above today: waiting to sell", systemImage: "arrow.up.to.line", color: Palette.sell)
        ForEach(above) { row($0) }
      }
      ForEach(atNow) { row($0) }
      nowLine
      if !below.isEmpty {
        ForEach(below) { row($0) }
        sideTitle("Below today: waiting to buy", systemImage: "arrow.down.to.line", color: Palette.buy)
      }
    }
  }

  private func sideTitle(_ title: LocalizedStringKey, systemImage: String, color: Color) -> some View {
    Label(title, systemImage: systemImage)
      .font(.caption.weight(.bold))
      .foregroundStyle(color)
      .padding(.vertical, 4)
  }

  private var nowLine: some View {
    HStack(spacing: 8) {
      Text("Now \(format(report.currentPrice))")
        .font(.caption.bold().monospacedDigit())
        .lineLimit(1)
        .fixedSize()
      Rectangle().fill(.primary.opacity(0.6)).frame(height: 1.5)
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .combine)
  }

  private func row(_ step: Step) -> some View {
    HStack(spacing: 10) {
      // How far from today first (what people compare), the price under it.
      VStack(alignment: .trailing, spacing: 0) {
        Text((step.offset + 0.025).formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())))
          .font(.caption.weight(.bold).monospacedDigit())
        Text(format(price(step)))
          .font(.caption.monospacedDigit())
          .foregroundStyle(Palette.secondaryText)
      }
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .frame(width: 72, alignment: .trailing)
      GeometryReader { geometry in
        let unit = (geometry.size.width - 4) / CGFloat(biggest)
        HStack(spacing: 4) {
          if step.buy > 0 {
            Capsule().fill(Palette.buy).frame(width: max(6, unit * CGFloat(step.buy)))
          }
          if step.sell > 0 {
            Capsule().fill(Palette.sell).frame(width: max(6, unit * CGFloat(step.sell)))
          }
          if step.buy + step.sell == 0 {
            Capsule().fill(.quaternary).frame(width: 6)
          }
        }
        .frame(maxHeight: .infinity)
      }
      .frame(height: 16)
      // The people waiting there, buyers in green and sellers in red, so nobody has to read the bar lengths.
      HStack(spacing: 4) {
        if step.buy > 0 { Text("\(step.buy)").foregroundStyle(Palette.buy) }
        if step.sell > 0 { Text("\(step.sell)").foregroundStyle(Palette.sell) }
      }
      .font(.caption.weight(.bold).monospacedDigit())
      .frame(minWidth: 30, alignment: .trailing)
      Text("You")
        .font(.caption.bold())
        .foregroundStyle(Palette.onTint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Palette.amber, in: .capsule)
        .opacity(holdsUser(step) ? 1 : 0)
        .accessibilityHidden(!holdsUser(step))
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Around \(format(price(step))): \(step.buy) buy alerts, \(step.sell) sell alerts")
  }
}

/// Weekly bull/bear vote for one stock.
struct VoteCard: View {
  var symbol: String
  var votes: FlockVotes
  var userVote: Bool?
  var vote: (Bool) -> Void
  @Environment(QuoteStore.self) private var quotes

  private var companyName: String {
    CompanyDirectory.name(for: symbol)
      ?? MarketMovers.shared.quotes.first { $0.symbol == symbol }.map(\.name.companyShortName)
      ?? symbol
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      // The company first, logo and name, so a ticker on its own never has to be recognised.
      HStack(spacing: 12) {
        TickerBadge(symbol: symbol, size: 40)
        VStack(alignment: .leading, spacing: 1) {
          Text(companyName)
            .font(.headline)
            .lineLimit(2)
          Text(symbol)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer(minLength: 8)
        // Today's price and move, as on every other stock row in the app.
        if let quote = quotes.quotes[symbol] {
          VStack(alignment: .trailing, spacing: 2) {
            Text(quote.formatted(quote.price))
              .font(.headline.monospacedDigit())
              .lineLimit(1)
            ChangeBadge(change: quote.change)
              .font(.subheadline)
              .lineLimit(1)
          }
          .fixedSize()
        }
      }
      .accessibilityElement(children: .combine)
      Text("Where's \(symbol) heading in the next 30 days?")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
      if let userVote {
        VStack(alignment: .leading, spacing: 8) {
          GeometryReader { geometry in
            HStack(spacing: 3) {
              Capsule().fill(Palette.green)
                .frame(width: max(6, (geometry.size.width - 3) * votes.bullShare))
              Capsule().fill(Palette.loss)
            }
          }
          .frame(height: 12)
          HStack {
            Label("\(votes.bullShare.formatted(.percent.precision(.fractionLength(0)))) up", systemImage: "arrow.up.right")
              .foregroundStyle(Palette.green)
            Spacer()
            Text("\(votes.total.formatted()) votes this week")
              .foregroundStyle(Palette.secondaryText)
            Spacer()
            Label("\((1 - votes.bullShare).formatted(.percent.precision(.fractionLength(0)))) down", systemImage: "arrow.down.right")
              .foregroundStyle(Palette.loss)
          }
          .font(.caption.weight(.semibold))
          Text("You voted \(userVote ? "up" : "down"). Tap to change.")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
      }
      HStack(spacing: 12) {
        voteButton(title: "Up", systemImage: "arrow.up.right", color: Palette.green, isSelected: userVote == true) { vote(true) }
        voteButton(title: "Down", systemImage: "arrow.down.right", color: Palette.loss, isSelected: userVote == false) { vote(false) }
      }
    }
    .padding(18)
    .cardStyle()
    .task(id: symbol) {
      guard quotes.quotes[symbol] == nil, let fresh = try? await QuoteService().quote(for: symbol) else { return }
      quotes.store(fresh)
    }
    .animation(.smooth, value: userVote)
    .sensoryFeedback(.success, trigger: userVote)
  }

  private func voteButton(title: String, systemImage: String, color: Color, isSelected: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .font(.headline)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .foregroundStyle(isSelected ? .white : color)
        .background(isSelected ? AnyShapeStyle(color) : AnyShapeStyle(color.opacity(0.12)), in: .rect(cornerRadius: 14))
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// Small bar chart of new alerts per week.
struct ActivityBars: View {
  var counts: [Int]

  /// One continuous line over the weeks, filled softly beneath, with this week as a dot: a trend reads at a glance,
  /// where eight bars spread across the card read as separate numbers.
  var body: some View {
    let points = Array(counts.enumerated())
    let top = Double(max(counts.max() ?? 1, 1))
    VStack(spacing: 6) {
      Chart(points, id: \.offset) { index, count in
        AreaMark(x: .value("Week", index), y: .value("Alerts", count))
          .foregroundStyle(LinearGradient(colors: [Palette.buy.opacity(0.28), Palette.buy.opacity(0.02)], startPoint: .top, endPoint: .bottom))
          .interpolationMethod(.monotone)
        LineMark(x: .value("Week", index), y: .value("Alerts", count))
          .foregroundStyle(Palette.buy)
          .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
          .interpolationMethod(.monotone)
        if index == counts.count - 1 {
          PointMark(x: .value("Week", index), y: .value("Alerts", count))
            .foregroundStyle(Palette.buy)
            .symbolSize(60)
            .annotation(position: .top, alignment: .trailing, spacing: 4) {
              Text("\(count)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(Palette.buy)
            }
        }
      }
      .chartXScale(domain: 0...max(counts.count - 1, 1))
      .chartYScale(domain: 0...(top * 1.25))
      .chartXAxis(.hidden)
      .chartYAxis(.hidden)
      HStack {
        Text("8 weeks ago")
        Spacer()
        Text("This week")
      }
      .font(.caption2.weight(.semibold))
      .foregroundStyle(Palette.secondaryText)
    }
    .accessibilityElement()
    .accessibilityLabel("New alerts per week for the last eight weeks")
    .accessibilityValue(counts.map(String.init).joined(separator: ", "))
  }
}

/// A short summary of the crowd on a stock, linking to the full report.
struct FlockTeaser: View {
  var symbol: String
  var quote: Quote?
  @Environment(FlockService.self) private var flock

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "The Flock", subtitle: "What other Owlfolio investors are planning")
      if !flock.isAvailable {
        EmptyHint(systemImage: "person.3", text: "Crowd statistics are coming soon.")
      } else if let report = flock.reports[symbol] {
        NavigationLink(value: CrowdReport(symbol: symbol)) {
          VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
              ConvictionGauge(score: report.conviction, diameter: 64)
              VStack(alignment: .leading, spacing: 4) {
                Text(report.convictionLabel)
                  .font(.headline)
                Text("\(report.watcherCount) investors · \(report.alertsThisWeek) new alerts this week")
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
                  .fixedSize(horizontal: false, vertical: true)
              }
              Spacer()
            }
            HStack {
              Text("Open full crowd report")
                .font(.subheadline.weight(.semibold))
              Spacer()
              Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
            }
            .foregroundStyle(.tint)
          }
          .padding(18)
          .cardStyle()
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
      } else {
        FlockLoadingState(minHeight: 100) {
          if let quote { await flock.load(symbol: symbol, currentPrice: quote.price) }
        }
      }
    }
  }
}
