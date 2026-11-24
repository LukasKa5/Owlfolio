import SwiftUI

/// Flame and day count shown in the Home toolbar, like a language-learning streak.
struct StreakChip: View {
  var streak: Int
  var isDoneToday: Bool

  var body: some View {
    HStack(spacing: 4) {
      Image(systemName: "flame.fill")
        .foregroundStyle(isDoneToday ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(Palette.secondaryText))
        .symbolEffect(.bounce, value: streak)
      // No "0" next to a grey flame before the first brief: the flame alone invites it.
      if streak > 0 {
        Text("\(streak)")
          .font(.headline.monospacedDigit())
          .contentTransition(.numericText())
      }
    }
    .animation(.snappy, value: streak)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(streak > 0 ? Text("\(streak)-day streak") : Text("No streak yet"))
    .accessibilityHint(isDoneToday ? "Today's brief is done" : "Today's brief is waiting")
  }
}
