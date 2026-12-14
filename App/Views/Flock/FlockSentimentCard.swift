import Charts
import SwiftUI

/// The flock's own fear and greed index, from everyone's anonymous daily check-ins: today's score on a gauge,
/// the last month as one bar a day, and what members say they're doing with their money.
struct FlockSentimentCard: View {
  var sentiment: FlockSentiment
  var mine: FlockCheckIn?

  private func color(for score: Double) -> Color {
    switch score {
    case ..<40: Palette.sell
    case ..<60: Palette.amber
    default: Palette.buy
    }
  }

  var body: some View {
    let score = sentiment.score
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 4) {
          Text("Flock Fear & Greed")
            .font(.headline)
          Text("From \(sentiment.recentCount.formatted()) anonymous check-ins this week")
            .font(.caption)
            .foregroundStyle(.white.opacity(0.8))
        }
        Spacer()
        if let change = sentiment.weekChange {
          Text("\(change >= 0 ? "+" : "")\(Int(change.rounded())) this week")
            .font(.caption.weight(.bold).monospacedDigit())
            .foregroundStyle(change >= 0 ? Palette.buy : Palette.sell)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((change >= 0 ? Palette.buy : Palette.sell).opacity(0.15), in: .capsule)
        }
      }

      HStack(spacing: 18) {
        SentimentGauge(score: score, color: color(for: score))
          .frame(width: 128, height: 74)
        VStack(alignment: .leading, spacing: 2) {
          Text(Int(score.rounded()), format: .number)
            .font(.largeTitle.bold().monospacedDigit())
            .foregroundStyle(color(for: score))
          Text(sentiment.label)
            .font(.headline)
          if let mine {
            Label("You: \(mine.feeling.title)", systemImage: mine.feeling.systemImage)
              .font(.caption.weight(.semibold))
              .foregroundStyle(.white.opacity(0.8))
          }
        }
        .fitsNumber(0.7)
      }

      MoodHistory(days: sentiment.days, color: color(for:))

      // Same sizes wherever the card shows, Home or the Flock: nothing here shrinks to fit.
      VStack(alignment: .leading, spacing: 10) {
        Text("This week, the flock is")
          .font(.subheadline.weight(.semibold))
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
          ForEach(FlockAction.allCases) { action in
            let share = sentiment.actions[action] ?? 0
            GridRow {
              Label(action.title, systemImage: action.systemImage)
                .font(.subheadline)
                .lineLimit(1)
                .gridColumnAlignment(.leading)
              Capsule().fill(.white.opacity(0.1))
                .overlay(alignment: .leading) {
                  Capsule().fill(action.tint)
                    .scaleEffect(x: max(0.03, share), anchor: .leading)
                }
                .frame(height: 8)
                .frame(minWidth: 60)
              Text(share, format: .percent.precision(.fractionLength(0)))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .gridColumnAlignment(.trailing)
            }
            .accessibilityElement(children: .combine)
          }
        }
      }
    }
    .padding(20)
    // The same navy card as Home's and the app icon's.
    .heroCardStyle()
  }
}

/// The last month of the flock's mood, one bar a day from a middle line: up for greed, down for fear, as far as the day
/// leaned, in that day's colour, today's at full strength. A calm month stays close to the line; a swing shows at once.
private struct MoodHistory: View {
  var days: [FlockSentiment.Day]
  var color: (Double) -> Color

  private let half: CGFloat = 24

  var body: some View {
    let shown = Array(days.suffix(30))
    // Scaled to the month's biggest swing, so a month between 40 and 65 still reads clearly.
    let widest = max(0.15, shown.map { abs($0.score - 50) / 50 }.max() ?? 0)
    VStack(spacing: 6) {
      // Across the whole card on any width: bars up to 10 points wide, the room left shared out between them.
      GeometryReader { geometry in
        let count = CGFloat(max(shown.count, 1))
        let width = min(10, max(3, (geometry.size.width - (count - 1) * 3) / count))
        let gap = count > 1 ? (geometry.size.width - count * width) / (count - 1) : 0
        HStack(alignment: .center, spacing: gap) {
          ForEach(Array(shown.enumerated()), id: \.offset) { index, day in
            let isToday = index == shown.count - 1
            let lean = (day.score - 50) / 50
            let height = max(3, half * CGFloat(abs(lean) / widest))
            Capsule()
              .fill(color(day.score).opacity(isToday ? 1 : 0.6))
              .frame(width: width, height: height)
              .offset(y: lean >= 0 ? -height / 2 : height / 2)
          }
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
      }
      .frame(height: half * 2)
      .background {
        Rectangle().fill(.white.opacity(0.18)).frame(height: 1)
      }
      HStack {
        Text("30 days ago")
        Spacer()
        Text("Today")
      }
      .font(.caption2.weight(.semibold))
      .foregroundStyle(.white.opacity(0.6))
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("The flock's mood over the last month")
    .accessibilityValue(Text(shown.first.map { "From \(Int($0.score.rounded())) to \(Int((shown.last?.score ?? $0.score).rounded()))" } ?? ""))
  }
}

/// A half-circle gauge from fear (red) to greed (green), with a needle at the score.
struct SentimentGauge: View {
  var score: Double
  var color: Color

  var body: some View {
    GeometryReader { geometry in
      let width = geometry.size.width
      let center = CGPoint(x: width / 2, y: geometry.size.height)
      let radius = width / 2 - 8
      ZStack {
        Path { path in
          path.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        }
        .stroke(AngularGradient(colors: [Palette.sell, Palette.amber, Palette.buy], center: UnitPoint(x: 0.5, y: 1),
                                startAngle: .degrees(180), endAngle: .degrees(360)),
                style: StrokeStyle(lineWidth: 12, lineCap: .round))
        let angle = Angle.degrees(180 + 180 * score / 100)
        Circle()
          .fill(.white)
          .overlay { Circle().strokeBorder(color, lineWidth: 3) }
          .frame(width: 20, height: 20)
          .position(x: center.x + radius * cos(angle.radians), y: center.y + radius * sin(angle.radians))
      }
    }
    .animation(.smooth, value: score)
    .accessibilityHidden(true)
  }
}

extension FlockFeeling {
  /// From red to green, so every option reads clearly on light and navy backgrounds.
  var tint: Color {
    switch self {
    case .fearful: Palette.sell
    case .worried: Color(red: 0.96, green: 0.52, blue: 0.24)
    case .calm: Color(red: 0.45, green: 0.55, blue: 0.66)
    case .confident: Color(red: 0.36, green: 0.78, blue: 0.42)
    case .greedy: Palette.buy
    }
  }
}

extension FlockAction {
  var tint: Color {
    switch self {
    case .buying: Palette.buy
    case .holding, .trimming: Color(red: 0.45, green: 0.55, blue: 0.66)
    case .waiting: Palette.amber
    case .selling: Palette.sell
    }
  }
}
