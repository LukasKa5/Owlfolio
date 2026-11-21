import Charts
import SwiftUI

/// "If you'd bought the dip": the user's buy zone played back over the past year. The year's prices with the zone
/// across them and a mint dot at every entry, how many times it happened, and what buying each time would be worth
/// today. The count and the picture are free; what each dip earned is Pro.
struct ZoneReplayCard: View {
  var replay: ZoneReplay
  var quote: Quote
  var isPro: Bool

  private var percent: FloatingPointFormatStyle<Double>.Percent {
    .percent.precision(.fractionLength(1)).sign(strategy: .always())
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: "clock.arrow.circlepath")
          .font(.headline)
          .foregroundStyle(Palette.buy)
          .frame(width: 36, height: 36)
          .background(Palette.buy.opacity(0.14), in: .circle)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text("If you'd bought the dip")
            .font(.headline)
          Text(headline)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      chart
        .frame(height: 140)

      if let average = replay.averageReturn {
        VStack(alignment: .leading, spacing: 12) {
          HStack(alignment: .firstTextBaseline) {
            Text("Buying every time, held to today")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
            Spacer()
            Text(average, format: percent)
              .font(.title3.bold().monospacedDigit())
              .foregroundStyle(average >= 0 ? Palette.gain : Palette.loss)
          }
          ForEach(replay.entries.suffix(4).reversed()) { entry in
            HStack {
              Circle().fill(Palette.buy).frame(width: 8, height: 8)
                .accessibilityHidden(true)
              Text(entry.date.formatted(.dateTime.day().month(.abbreviated)))
                .font(.subheadline.weight(.semibold))
              Text("at \(quote.formatted(entry.price))")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
              Spacer()
              Text(entry.returnSince, format: percent)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(entry.returnSince >= 0 ? Palette.gain : Palette.loss)
            }
            .accessibilityElement(children: .combine)
          }
        }
        .proLocked(!isPro, message: "See what every dip into your zone would have earned", feature: .odds)
      }

      Text("Past prices, not a promise. Dips can keep falling.")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .padding(18)
    .cardStyle()
  }

  private var headline: String {
    let count = replay.entries.count
    if count == 0, let missed = replay.missedBy {
      return String(localized: "In the past year \(replay.symbol) never came down to your zone. Its lowest close stayed \(missed.formatted(.percent.precision(.fractionLength(1)))) above it.")
    }
    return count == 1
      ? String(localized: "In the past year \(replay.symbol) came down into your buy zone once.")
      : String(localized: "In the past year \(replay.symbol) came down into your buy zone \(count) times.")
  }

  private var chart: some View {
    let entries = Set(replay.entries.map(\.index))
    return Chart {
      RectangleMark(yStart: .value("Low", replay.zone.lowerBound), yEnd: .value("High", replay.zone.upperBound))
        .foregroundStyle(Palette.buy.opacity(0.18))
      ForEach(Array(replay.closes.enumerated()), id: \.offset) { index, close in
        LineMark(x: .value("Day", index), y: .value("Price", close))
          .foregroundStyle(.primary.opacity(0.75))
          .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
          .interpolationMethod(.monotone)
        if entries.contains(index) {
          PointMark(x: .value("Day", index), y: .value("Price", close))
            .foregroundStyle(Palette.buy)
            .symbolSize(70)
        }
      }
    }
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .chartYScale(domain: domain)
    .accessibilityElement()
    .accessibilityLabel("The past year of \(replay.symbol) prices with your buy zone")
    .accessibilityValue(Text(headline))
  }

  private var domain: ClosedRange<Double> {
    let low = min(replay.closes.min() ?? 0, replay.zone.lowerBound)
    let high = max(replay.closes.max() ?? 1, replay.zone.upperBound)
    let pad = (high - low) * 0.08
    return max(0, low - pad)...(high + pad)
  }
}
