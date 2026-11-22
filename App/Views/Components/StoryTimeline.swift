import SwiftUI

/// One moment in a story the app plays out, like "Dippy checks the price".
struct StoryStep {
  var symbol: String
  var title: LocalizedStringKey
  var detail: LocalizedStringKey
}

/// A few moments as a timeline that plays itself: each stop lights up mint when it's reached, the line to the next one
/// fills in, and the moment happening now says so. The owner drives `phase` (the step happening now; `steps.count`
/// once all are done), so a picture beside it can play in step. Used by the intro's last step and every Pro tour, so
/// they read as one.
struct StoryTimeline: View {
  var steps: [StoryStep]
  var phase: Int
  /// The "Now" chip on the moment playing. Stories that explain a feature rather than tell what's happening leave it out.
  var showsNow = false
  /// The line under each title. Short screens, like iPhone Duo's outer display, show the titles alone.
  var showsDetails = true

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(steps.indices, id: \.self) { index in
        let isReached = phase >= index
        let isNow = phase == index
        HStack(alignment: .top, spacing: 14) {
          VStack(spacing: 0) {
            Image(systemName: steps[index].symbol)
              .font(.subheadline.weight(.bold))
              .foregroundStyle(isReached ? Brand.owlInk : .white.opacity(0.75))
              .frame(width: 36, height: 36)
              .background(isReached ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(.white.opacity(0.12)), in: .circle)
              .overlay {
                Circle()
                  .stroke(Brand.mint.opacity(isNow ? 0.4 : 0), lineWidth: 6)
                  .scaleEffect(isNow ? 1.28 : 1)
              }
              .accessibilityHidden(true)
            if index < steps.count - 1 {
              ZStack(alignment: .top) {
                Capsule().fill(.white.opacity(0.16))
                Capsule().fill(Brand.mint)
                  .scaleEffect(x: 1, y: phase > index ? 1 : 0, anchor: .top)
              }
              .frame(width: 3)
              .frame(minHeight: 16, maxHeight: .infinity)
              .padding(.vertical, 4)
            }
          }
          VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
              Text(steps[index].title)
                .font(.headline)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
              if isNow && showsNow {
                Text("Now")
                  .font(.caption2.weight(.heavy))
                  .foregroundStyle(Brand.owlInk)
                  .padding(.horizontal, 8)
                  .padding(.vertical, 3)
                  .background(Brand.mint, in: .capsule)
                  .transition(.scale.combined(with: .opacity))
              }
            }
            if showsDetails {
              Text(steps[index].detail)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          // The title's first line centred on its symbol.
          .padding(.top, 5)
          .padding(.bottom, index < steps.count - 1 ? (showsDetails ? 16 : 10) : 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .opacity(isReached ? 1 : 0.55)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isNow && showsNow ? Text("Now") : isReached ? Text("Done") : Text(""))
      }
    }
    .padding(showsDetails ? 20 : 16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 24, style: .continuous))
    .animation(.smooth(duration: 0.6), value: phase)
  }

  /// Plays a story for as long as the view is on screen: each step for `hold`, all done for `rest`, then again.
  /// With Reduce Motion everything shows as done, still.
  static func play(steps: Int, hold: Duration = .seconds(3), rest: Duration = .seconds(3), reduceMotion: Bool,
                   update: @MainActor (Int) -> Void) async {
    if reduceMotion {
      await update(steps)
      return
    }
    while !Task.isCancelled {
      for step in 0...steps {
        await update(step)
        try? await Task.sleep(for: step == steps ? rest : hold)
        if Task.isCancelled { return }
      }
    }
  }
}
