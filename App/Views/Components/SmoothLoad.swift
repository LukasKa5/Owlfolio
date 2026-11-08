import SwiftUI

/// Builds a heavy screen only once it's on screen. The first frame is a light placeholder in the screen's own shapes,
/// so a push or a tab switch slides at full speed; the charts and numbers then fade in, the way Apple's own apps
/// fill in after a transition. Each screen pays this once: after that its content stays built.
struct SmoothLoad<Content: View, Placeholder: View>: View {
  /// How long to wait before building: about a push's length, so the work never lands mid-slide.
  var delay: Duration = .milliseconds(280)
  @ViewBuilder var content: () -> Content
  @ViewBuilder var placeholder: () -> Placeholder
  @State private var isReady = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ZStack(alignment: .top) {
      Rectangle().fill(Palette.canvas).ignoresSafeArea()
      if isReady {
        content()
          .transition(.opacity)
      } else {
        placeholder()
          .transition(.opacity)
          .accessibilityLabel("Loading")
      }
    }
    .task {
      guard !isReady else { return }
      try? await Task.sleep(for: delay)
      withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { isReady = true }
    }
  }
}

extension SmoothLoad where Placeholder == SkeletonCards {
  init(delay: Duration = .milliseconds(280), heroHeight: CGFloat = 300, cards: Int = 3, @ViewBuilder content: @escaping () -> Content) {
    self.init(delay: delay, content: content) { SkeletonCards(heroHeight: heroHeight, cards: cards) }
  }
}

/// The placeholder: a navy hero and a few cards in the app's own shapes, gently shimmering.
struct SkeletonCards: View {
  var heroHeight: CGFloat = 300
  var cards = 3

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      RoundedRectangle(cornerRadius: 28, style: .continuous)
        .fill(Brand.nightMiddle)
        .frame(height: heroHeight)
        .overlay(alignment: .topLeading) {
          VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(.white.opacity(0.12)).frame(width: 110, height: 12)
            Capsule().fill(.white.opacity(0.16)).frame(width: 180, height: 30)
          }
          .padding(20)
        }
      ForEach(0..<cards, id: \.self) { _ in
        VStack(alignment: .leading, spacing: 12) {
          Capsule().fill(.quaternary).frame(width: 150, height: 18)
          RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(Palette.card)
            .frame(height: 120)
        }
      }
    }
    .shimmering()
    .padding(.horizontal, 20)
    .padding(.top, 12)
    .frame(maxWidth: 700)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .background(Palette.canvas)
    .accessibilityHidden(true)
  }
}

extension View {
  /// A soft light sweeping across, so a placeholder reads as "loading", not "empty".
  func shimmering() -> some View { modifier(Shimmer()) }
}

private struct Shimmer: ViewModifier {
  @State private var phase: CGFloat = -1
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    content
      .overlay {
        if !reduceMotion {
          GeometryReader { geometry in
            LinearGradient(colors: [.clear, .white.opacity(0.12), .clear], startPoint: .leading, endPoint: .trailing)
              .frame(width: geometry.size.width * 0.6)
              .offset(x: phase * geometry.size.width * 1.6)
          }
          .mask(content)
          .allowsHitTesting(false)
        }
      }
      .onAppear {
        guard !reduceMotion else { return }
        withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1 }
      }
  }
}
