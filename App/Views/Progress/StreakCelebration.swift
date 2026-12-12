import SwiftUI

/// The end of the daily brief: the flame comes up, the number rolls over from yesterday's to today's with a thump,
/// and the week fills in today's flame. With Reduce Motion, the finished picture.
struct StreakCelebration: View {
  var progress: ProgressStore
  /// Bumped when the brief is finished, which starts the celebration.
  var trigger: Int
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var shown = 0
  @State private var flameScale = 0.4
  @State private var rolled = 0

  private var streak: Int { progress.streak }

  var body: some View {
    VStack(spacing: 22) {
      Image(systemName: "flame.fill")
        .font(.system(size: 96))
        .foregroundStyle(Palette.amber.gradient)
        .scaleEffect(flameScale)
        .symbolEffect(.bounce, value: rolled)
        .padding(.top, 20)
        .accessibilityHidden(true)

      VStack(spacing: 2) {
        Text(shown, format: .number)
          .font(.system(size: 76, weight: .heavy, design: .rounded).monospacedDigit())
          .foregroundStyle(Palette.amber)
          .contentTransition(.numericText(value: Double(shown)))
        Text("day streak!")
          .font(.title2.bold())
        Text("Come back tomorrow to keep it going.")
          .foregroundStyle(Palette.secondaryText)
          .multilineTextAlignment(.center)
          .padding(.top, 4)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("\(streak)-day streak!"))

      StreakWeek(progress: progress, celebrate: rolled)
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .cardStyle()
    }
    .frame(maxWidth: .infinity)
    .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: rolled)
    .task(id: trigger) { await play() }
  }

  private func play() async {
    if reduceMotion || trigger == 0 {
      shown = streak
      flameScale = 1
      rolled = trigger
      return
    }
    shown = max(0, streak - 1)
    flameScale = 0.4
    withAnimation(.bouncy(duration: 0.6, extraBounce: 0.2)) { flameScale = 1 }
    try? await Task.sleep(for: .seconds(0.7))
    withAnimation(.spring(duration: 0.5, bounce: 0.35)) {
      shown = streak
      rolled += 1
    }
  }
}
