import SwiftUI
import WidgetKit

/// The moment someone becomes a Pro member, as a little scene rather than a message. Under Dippy's night sky the moon
/// comes up, Dippy looks up, and his top hat drops onto his head with a bounce, a burst of confetti, and a tap of
/// haptics. Then the welcome and what's now unlocked settle in, one line at a time. It stays until they're ready.
struct ProWelcomeView: View {
  var onDone: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var moonUp = false
  @State private var owlIn = false
  @State private var hatDown = false
  @State private var joy = 0.0
  @State private var wings = 0.0
  @State private var confetti = 0
  @State private var landed = 0
  @State private var titleIn = false
  @State private var linesIn = 0
  @State private var buttonIn = false

  private static let owlWidth: CGFloat = 170
  private var scale: CGFloat { Self.owlWidth / 428 }

  private var unlocked: [(String, LocalizedStringKey)] {
    [("bell.badge.fill", "Every smart alert, on every stock"),
     ("chart.line.uptrend.xyaxis", "Your odds and your portfolio's risk"),
     ("person.3.fill", "The full flock report")]
  }

  var body: some View {
    ZStack {
      LinearGradient(colors: [Brand.nightBottom, Brand.nightMiddle, Brand.nightTop], startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea()
      NightStars()
        .ignoresSafeArea()
      GeometryReader { geometry in
        Circle()
          .fill(Color(red: 1, green: 0.92, blue: 0.72))
          .frame(width: 74, height: 74)
          .shadow(color: Color(red: 1, green: 0.9, blue: 0.65).opacity(0.7), radius: 34)
          .position(x: geometry.size.width * 0.78, y: moonUp ? geometry.size.height * 0.12 : geometry.size.height * 0.34)
          .opacity(moonUp ? 1 : 0)
      }
      VStack(spacing: 0) {
        Spacer(minLength: 20)
        dippy
          .scaleEffect(owlIn ? 1 : 0.5, anchor: .bottom)
          .opacity(owlIn ? 1 : 0)
        VStack(spacing: 8) {
          Text("Welcome to Pro")
            .font(.system(size: 38, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
          Text("Dippy is watching everything now.")
            .font(.body)
            .foregroundStyle(.white.opacity(0.75))
        }
        .multilineTextAlignment(.center)
        .padding(.top, 24)
        .opacity(titleIn ? 1 : 0)
        .offset(y: titleIn ? 0 : 14)

        VStack(alignment: .leading, spacing: 16) {
          ForEach(Array(unlocked.enumerated()), id: \.offset) { index, line in
            HStack(spacing: 14) {
              Image(systemName: line.0)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Brand.mint)
                .frame(width: 34, height: 34)
                .background(Brand.mint.opacity(0.14), in: .circle)
              Text(line.1)
                .font(.body.weight(.medium))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(linesIn > index ? 1 : 0)
            .offset(y: linesIn > index ? 0 : 12)
          }
        }
        .frame(maxWidth: 340, alignment: .leading)
        .padding(.top, 28)
        .padding(.horizontal, 28)
        Spacer(minLength: 20)
        VStack(spacing: 6) {
          Button {
            DippyOutfit.equipped = .topHat
            WidgetCenter.shared.reloadAllTimelines()
            onDone()
          } label: {
            Text("Keep the Top Hat On")
              .font(.headline)
              .foregroundStyle(Brand.owlInk)
              .frame(maxWidth: .infinity, minHeight: 54)
              .background(Brand.mint, in: .capsule)
          }
          .buttonStyle(.plain)
          Button("Not Now", action: onDone)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.75))
            .frame(minHeight: 44)
        }
        .frame(maxWidth: 420)
        .padding(.horizontal, 28)
        .padding(.bottom, 12)
        .opacity(buttonIn ? 1 : 0)
      }
      Confetti(trigger: confetti)
        .allowsHitTesting(false)
    }
    .environment(\.colorScheme, .dark)
    .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: landed)
    .sensoryFeedback(.success, trigger: confetti)
    .accessibilityElement(children: .contain)
    .task { await play() }
  }

  /// Dippy, with his hat drawn separately so it can fall into place exactly where it sits when worn.
  private var dippy: some View {
    let height = Self.owlWidth * 492 / 428
    let hatRoom: CGFloat = 170 * scale
    return ZStack(alignment: .bottom) {
      // Moonlight behind him, so his dark hat stands out against the night.
      RadialGradient(colors: [Color(red: 0.55, green: 0.8, blue: 0.9).opacity(0.5), .clear], center: .center, startRadius: 20, endRadius: 230)
        .frame(width: 460, height: 460)
        .offset(y: 60)
        .opacity(hatDown ? 1 : 0)
        .allowsHitTesting(false)
      OwlMark(leftWing: wings, rightWing: wings, joy: joy)
        .environment(\.dippyOutfit, DippyOutfit.none)
        .frame(width: Self.owlWidth, height: height)
      Canvas { context, _ in
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -298, y: -(290 - 170))
        var drawing = context
        DippyOutfit.topHat.draw(in: &drawing, body: Path())
      }
      .frame(width: Self.owlWidth, height: height + hatRoom)
      .offset(y: hatDown ? 0 : -420)
      .opacity(hatDown ? 1 : 0)
      .accessibilityHidden(true)
    }
    .frame(width: Self.owlWidth, height: height + hatRoom, alignment: .bottom)
  }

  private func play() async {
    if reduceMotion {
      moonUp = true; owlIn = true; hatDown = true; titleIn = true; linesIn = unlocked.count; buttonIn = true
      return
    }
    withAnimation(.smooth(duration: 1.1)) { moonUp = true }
    try? await Task.sleep(for: .seconds(0.25))
    withAnimation(.spring(duration: 0.6, bounce: 0.35)) { owlIn = true }
    try? await Task.sleep(for: .seconds(0.75))
    withAnimation(.spring(duration: 0.55, bounce: 0.5)) { hatDown = true }
    try? await Task.sleep(for: .seconds(0.3))
    landed += 1
    confetti += 1
    withAnimation(.easeOut(duration: 0.3)) { joy = 1 }
    for _ in 0..<3 {
      withAnimation(.easeOut(duration: 0.13)) { wings = 0.9 }
      try? await Task.sleep(for: .seconds(0.13))
      withAnimation(.easeIn(duration: 0.13)) { wings = 0 }
      try? await Task.sleep(for: .seconds(0.13))
    }
    withAnimation(.smooth(duration: 0.5)) { titleIn = true }
    try? await Task.sleep(for: .seconds(0.35))
    for index in unlocked.indices {
      withAnimation(.smooth(duration: 0.4)) { linesIn = index + 1 }
      try? await Task.sleep(for: .seconds(0.16))
    }
    withAnimation(.smooth(duration: 0.4)) { buttonIn = true }
    try? await Task.sleep(for: .seconds(1.2))
    withAnimation(.easeInOut(duration: 0.4)) { joy = 0 }
  }
}

/// A quiet field of stars that twinkle.
private struct NightStars: View {
  private static let stars: [(x: Double, y: Double, r: Double, phase: Double)] = {
    var generator = SystemRandomNumberGenerator()
    return (0..<60).map { _ in
      (Double.random(in: 0...1, using: &generator), Double.random(in: 0...0.7, using: &generator),
       Double.random(in: 0.7...1.8, using: &generator), Double.random(in: 0...6.28, using: &generator))
    }
  }()

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 20)) { timeline in
      Canvas { context, size in
        let t = timeline.date.timeIntervalSinceReferenceDate
        for star in Self.stars {
          let glow = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 1.3 + star.phase))
          let rect = CGRect(x: star.x * size.width - star.r, y: star.y * size.height - star.r, width: star.r * 2, height: star.r * 2)
          context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(glow)))
        }
      }
    }
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }
}
