import SwiftUI

/// The first second of every launch: Dippy on the icon's navy, the same color as the system launch screen so there's
/// no flash. He blinks once, takes a small breath in, and then becomes a window: the owl's shape opens up and grows
/// past the edges, revealing the app through it. One motion, about a second, and a tap skips it.
struct SplashView: View {
  /// The moment the owl starts opening, so the app behind can settle into place with it.
  var onReveal: () -> Void = {}
  var onFinish: () -> Void

  private enum Phase { case owl, breath, reveal }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var phase = Phase.owl
  @State private var blink = 0.0
  @State private var appeared = false
  @State private var fadesOut = false
  @State private var isDone = false
  /// How much the owl-shaped hole has grown: from the owl's breathed-in size to far past the screen's edges.
  @State private var holeScale: CGFloat = 0.88

  private let owlWidth: CGFloat = 112

  var body: some View {
    GeometryReader { geometry in
      ZStack {
        if phase == .reveal {
          // The navy with an owl-shaped hole, growing until the whole app shows through.
          ZStack {
            Brand.nightMiddle
            OwlMark()
              .frame(width: owlWidth, height: owlWidth * 1.15)
              .scaleEffect(holeScale)
              .blendMode(.destinationOut)
          }
          .compositingGroup()
        } else {
          Brand.nightMiddle
          OwlMark(blink: blink)
            .frame(width: owlWidth, height: owlWidth * 1.15)
            .scaleEffect(phase == .breath ? 0.88 : (appeared ? 1 : 0.94))
            .opacity(appeared ? 1 : 0)
        }
      }
      .frame(width: geometry.size.width, height: geometry.size.height)
    }
    .ignoresSafeArea()
    .opacity(fadesOut ? 0 : 1)
    .contentShape(.rect)
    .onTapGesture { finish() }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Dipwise")
    .accessibilityAddTraits(.isButton)
    .accessibilityHint("Skips the intro")
    .task { await play() }
  }

  private func play() async {
    if reduceMotion {
      appeared = true
      try? await Task.sleep(for: .seconds(0.5))
      withAnimation(.easeInOut(duration: 0.3)) { fadesOut = true }
      try? await Task.sleep(for: .seconds(0.3))
      finish()
      return
    }
    withAnimation(.smooth(duration: 0.25)) { appeared = true }
    try? await Task.sleep(for: .seconds(0.3))
    withAnimation(.easeInOut(duration: 0.08)) { blink = 1 }
    try? await Task.sleep(for: .seconds(0.1))
    withAnimation(.easeInOut(duration: 0.12)) { blink = 0 }
    try? await Task.sleep(for: .seconds(0.18))
    // A breath in, then the owl opens into the app.
    withAnimation(.easeInOut(duration: 0.2)) { phase = .breath }
    try? await Task.sleep(for: .seconds(0.2))
    revealStart()
    try? await Task.sleep(for: .seconds(0.5))
    finish()
  }

  /// Switches to the hole at the owl's breathed-in size, then lets it grow past every edge.
  private func revealStart() {
    var instant = Transaction()
    instant.disablesAnimations = true
    withTransaction(instant) { phase = .reveal }
    onReveal()
    // Slow at first, then rushing outward, the way a camera flies through a window.
    withAnimation(.timingCurve(0.6, 0, 0.85, 0.3, duration: 0.5)) {
      holeScale = 60
    }
  }

  private func finish() {
    guard !isDone else { return }
    isDone = true
    onFinish()
  }
}
