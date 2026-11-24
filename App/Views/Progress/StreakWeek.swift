import SwiftUI

/// The last seven days, ending today: a flame on each day with a brief, an empty ring otherwise. Today's ring is drawn
/// a little stronger, so it's clear which day is still open. Used on the progress page and at the end of the brief.
struct StreakWeek: View {
  var progress: ProgressStore
  var celebrate = 0

  var body: some View {
    let calendar = Calendar.current
    let days = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: .now) }
    HStack {
      ForEach(days, id: \.self) { day in
        let isToday = calendar.isDateInToday(day)
        let isDone = progress.wasCheckedIn(on: day)
        VStack(spacing: 6) {
          Text(day, format: .dateTime.weekday(.narrow))
            .font(.caption.weight(isToday ? .heavy : .semibold))
            .foregroundStyle(isToday ? AnyShapeStyle(.primary) : AnyShapeStyle(Palette.secondaryText))
          Group {
            if isDone {
              Image(systemName: "flame.fill")
                .foregroundStyle(Palette.amber)
                .symbolEffect(.bounce, value: isToday ? celebrate : 0)
            } else {
              Image(systemName: "circle")
                .foregroundStyle(isToday ? AnyShapeStyle(Palette.secondaryText) : AnyShapeStyle(.quaternary))
            }
          }
          .font(.title3)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isToday ? Text("Today") : Text(day.formatted(.dateTime.weekday(.wide))))
        .accessibilityValue(isDone ? Text("Done") : Text("Missed"))
      }
    }
  }
}
