import SwiftUI
import WidgetKit

/// Two Flock widgets no other stock app can have, because they're built from what Dipwise investors actually plan:
/// the crowd's mood, and the stocks sitting in the crowd's buy zone right now.
struct FlockProvider: TimelineProvider {
  func placeholder(in context: Context) -> FlockEntry { FlockEntry(date: .now, snapshot: .sample, isPro: true) }

  func getSnapshot(in context: Context, completion: @escaping (FlockEntry) -> Void) {
    let snapshot = FlockSnapshot.load()
    completion(FlockEntry(date: .now, snapshot: snapshot ?? (context.isPreview ? .sample : nil), isPro: Self.isPro))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<FlockEntry>) -> Void) {
    let entry = FlockEntry(date: .now, snapshot: FlockSnapshot.load(), isPro: Self.isPro)
    completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(WidgetData.refresh))))
  }

  static var isPro: Bool { AppGroup.defaults.bool(forKey: "isPro") }
}

struct FlockEntry: TimelineEntry {
  var date: Date
  var snapshot: FlockSnapshot?
  var isPro: Bool
}

/// How the whole flock feels about the market this week.
struct FlockMoodWidget: Widget {
  let kind = "FlockMoodWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: FlockProvider()) { entry in
      FlockMoodView(entry: entry)
    }
    .configurationDisplayName("Flock Mood")
    .description("How bullish Owlfolio investors are this week.")
    .supportedFamilies([.systemSmall])
  }
}

struct FlockMoodView: View {
  var entry: FlockEntry

  var body: some View {
    Group {
      if let snapshot = entry.snapshot {
        let bull = snapshot.bullShare
        VStack(alignment: .leading, spacing: 4) {
          WidgetHeader("Flock mood")
          Spacer(minLength: 0)
          Text(bull.formatted(.percent.precision(.fractionLength(0))))
            .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(bull >= 0.5 ? Glance.buy : Glance.sell)
            .minimumScaleFactor(0.6)
          Text("of the flock is bullish")
            .font(.caption.weight(.semibold))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
          GeometryReader { geometry in
            HStack(spacing: 3) {
              Capsule().fill(Glance.buy).frame(width: max(6, geometry.size.width * bull - 1.5))
              Capsule().fill(Glance.sell)
            }
          }
          .frame(height: 6)
          .padding(.top, 4)
          Text("\(snapshot.investors.formatted()) investors")
            .font(.caption2)
            .foregroundStyle(Glance.secondary)
            .padding(.top, 2)
        }
      } else {
        emptyFlock
      }
    }
    .foregroundStyle(Glance.text)
    .dipwiseWidgetBackground()
    .widgetURL(URL(string: "dipwise://flock"))
  }
}

/// Stocks inside the crowd's buy zone, ranked by how eager the crowd is. A Pro widget.
struct FlockZonesWidget: Widget {
  let kind = "FlockZonesWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: FlockProvider()) { entry in
      FlockZonesView(entry: entry)
    }
    .configurationDisplayName("Dip Radar")
    .description("Stocks in the crowd's buy zone right now, ranked by how eager the flock is to buy.")
    .supportedFamilies([.systemMedium])
  }
}

struct FlockZonesView: View {
  var entry: FlockEntry

  var body: some View {
    Group {
      if let picks = entry.snapshot?.picks, !picks.isEmpty {
        VStack(alignment: .leading, spacing: 6) {
          WidgetHeader("Dip Radar")
          ForEach(Array(picks.prefix(3).enumerated()), id: \.element.id) { index, pick in
            Link(destination: URL(string: "dipwise://stock/\(pick.symbol)")!) {
              HStack(spacing: 8) {
                WidgetBadge(symbol: pick.symbol, size: 24)
                Text(pick.symbol).font(.subheadline.bold()).lineLimit(1)
                Spacer(minLength: 4)
                Text(pick.isInZone ? "In zone" : "\(pick.distance.formatted(.percent.precision(.fractionLength(1)))) away")
                  .font(.caption.weight(.semibold).monospacedDigit())
                  .foregroundStyle(pick.isInZone ? Glance.buy : Glance.secondary)
                  .lineLimit(1)
                Text("\(pick.conviction)")
                  .font(.caption.weight(.bold).monospacedDigit())
                  .frame(width: 30, height: 20)
                  .background(Glance.tile, in: .capsule)
              }
            }
            .blur(radius: !entry.isPro && index > 0 ? 6 : 0)
          }
          if !entry.isPro {
            Text("See the whole radar with Owlfolio Pro")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(Glance.buy)
          }
          Spacer(minLength: 0)
        }
      } else {
        emptyFlock
      }
    }
    .foregroundStyle(Glance.text)
    .dipwiseWidgetBackground()
    .widgetURL(URL(string: "dipwise://flock"))
  }
}

private var emptyFlock: some View {
  VStack(spacing: 8) {
    WidgetOwl(size: 36)
    Text("Open the Flock in Owlfolio to see what investors are doing.")
      .font(.caption.weight(.semibold))
      .multilineTextAlignment(.center)
      .foregroundStyle(Glance.secondary)
  }
}
