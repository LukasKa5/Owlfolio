import SwiftUI

/// The step before the plan is revealed: a promise to Dippy, in the person's own words (their buy zone, what they came
/// for), sealed by holding him. Then the plan comes together line by line, so they see the work done for them.
///
/// Why: people keep commitments they make actively and in their own words, and value what they watch being made for
/// them. Holding (not tapping) makes it a deliberate act, the way Fabulous and Duolingo ask for theirs.
struct PromiseStep: View {
  @Bindable var model: OnboardingModel
  @Environment(\.introSpace) private var space
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// How many lines of the plan have come together so far.
  @State private var built = 0

  private var plan: [(symbol: String, text: String)] {
    var lines: [(String, String)] = []
    let watched = model.selected.isEmpty ? model.previewSymbols : model.selected
    lines.append(("eye.fill", String(localized: "Watching \(watched.formatted(.list(type: .and)))")))
    if let quote = model.focusQuote, model.zoneUpper > 0 {
      lines.append(("arrow.down.to.line.compact",
                    String(localized: "Buy zone set: \(quote.formatted(model.zoneLower))–\(quote.formatted(model.zoneUpper))")))
      if let odds = AlertOdds(rule: AlertRule(kind: .buyZone, lower: model.zoneLower, upper: model.zoneUpper), quote: quote) {
        lines.append(("dice.fill", String(localized: "Odds worked out: \(odds.monthChance.formatted(.percent.precision(.fractionLength(0)))) within 30 days")))
      }
    }
    lines.append(("moon.stars.fill", String(localized: "Dippy on watch, day and night")))
    return lines
  }

  /// Laid out from the top: the title, Dippy in his ring right under it (the thing to touch, where the eye already
  /// is), then the promise in the person's words, which becomes their plan. The rest of the room goes below.
  var body: some View {
    VStack(spacing: space.isCompactIntro ? 14 : 26) {
      StepTitle(title: model.promised ? "Your plan is *ready.*" : "Make a *promise.*",
                message: model.promised ? "Dippy has it from here." : "Plans only work if you keep them. Dippy will help.")
        .padding(.top, space.isCompactIntro ? 4 : 24)
        .contentTransition(.opacity)
        .animation(.smooth, value: model.promised)
      Spacer(minLength: 0)
      HoldToPromise(isDone: model.promised, size: space.isCompactIntro ? 96 : min(150, space.height * 0.2)) {
        model.promised = true
        model.complete("promise")
      }
      card
        .padding(.horizontal, 20)
        .frame(maxWidth: 520)
      // Twice the room below as above: the group sits a little high, where the eye rests.
      Spacer(minLength: 0)
      Spacer(minLength: 0)
    }
    .task(id: model.promised) {
      guard model.promised else { return }
      // The plan comes together a line at a time.
      for index in plan.indices {
        if !reduceMotion { try? await Task.sleep(for: .seconds(0.55)) }
        withAnimation(.snappy) { built = index + 1 }
      }
      if !reduceMotion { try? await Task.sleep(for: .seconds(0.4)) }
      withAnimation(.smooth) { model.planReady = true }
    }
  }

  /// The promise in the person's words, then the plan being built in its place.
  private var card: some View {
    VStack(alignment: .leading, spacing: 14) {
      if model.promised {
        ForEach(Array(plan.enumerated()), id: \.offset) { index, line in
          let isDone = index < built
          HStack(spacing: 12) {
            Image(systemName: isDone ? "checkmark.circle.fill" : line.symbol)
              .font(.headline)
              .foregroundStyle(isDone ? Brand.mint : .white.opacity(0.5))
              .frame(width: 26)
              .contentTransition(.symbolEffect(.replace))
            Text(line.text)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(.white.opacity(isDone ? 1 : 0.55))
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
          }
          .accessibilityElement(children: .combine)
        }
      } else {
        ForEach(model.promises, id: \.self) { line in
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "hand.raised.fill")
              .font(.subheadline)
              .foregroundStyle(Palette.amber)
              .frame(width: 26)
              .accessibilityHidden(true)
            Text(line)
              .font(.headline)
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
          }
        }
      }
    }
    .padding(20)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 24))
    .overlay {
      RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.12), lineWidth: 1)
    }
    .animation(.smooth, value: model.promised)
  }
}

/// Dippy in a ring that fills while he's held. Let go early and it drains back; hold to the end and the promise is
/// made. VoiceOver users make it with a single activation.
private struct HoldToPromise: View {
  var isDone: Bool
  var size: CGFloat
  var onPromise: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var fill = 0.0
  @State private var isPressing = false

  private static let duration = 1.4

  var body: some View {
    VStack(spacing: 10) {
      ZStack {
        Circle()
          .fill(Brand.nightMiddle)
        Circle()
          .stroke(.white.opacity(0.14), lineWidth: 8)
        Circle()
          .trim(from: 0, to: isDone ? 1 : fill)
          .stroke(Brand.mint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
          .rotationEffect(.degrees(-90))
        LivelyOwl(hopsOnTap: false, mood: .calm)
          .frame(width: size * 0.5, height: size * 0.58)
          .scaleEffect(isPressing && !isDone ? 0.92 : 1)
          // The ring takes the touch, so Dippy doesn't answer a hold with his own tap reactions.
          .allowsHitTesting(false)
          .animation(.bouncy, value: isPressing)
      }
      .frame(width: size, height: size)
      .contentShape(.circle)
      .onLongPressGesture(minimumDuration: Self.duration, maximumDistance: 60) {
        guard !isDone else { return }
        onPromise()
      } onPressingChanged: { pressing in
        guard !isDone else { return }
        isPressing = pressing
        if pressing {
          withAnimation(.linear(duration: Self.duration)) { fill = 1 }
        } else {
          withAnimation(.smooth(duration: 0.4)) { fill = 0 }
        }
      }
      .sensoryFeedback(.impact(weight: .light), trigger: isPressing) { _, pressing in pressing }
      // What to do is said once, on the intro's button below; here only the gesture, shown on Dippy himself.
      .overlay(alignment: .bottomTrailing) {
        CoachHand(motion: .tap, isActive: !isDone && !isPressing)
          .offset(x: -size * 0.08, y: -size * 0.12)
      }
    }
    .animation(.smooth, value: isDone)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(isDone ? "Promise made" : "Hold Dippy to promise")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction {
      guard !isDone else { return }
      onPromise()
    }
  }
}
