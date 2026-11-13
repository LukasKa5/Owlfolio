import SwiftUI

/// The first moment of every launch: Dippy and the Dipwise name, still, on the icon's navy, the same color as the
/// system launch screen so there's no flash. Nothing moves, so nothing can stutter while the app loads underneath; it
/// simply fades away once Home is ready. A tap skips it.
struct SplashView: View {
  var onFinish: () -> Void

  @State private var isDone = false

  var body: some View {
    ZStack {
      Rectangle().fill(Brand.nightMiddle).ignoresSafeArea()
      VStack(spacing: 18) {
        OwlMark()
          .frame(width: 104, height: 120)
        Text(verbatim: "Owlfolio")
          .font(.system(size: 34, weight: .bold, design: .rounded))
          .foregroundStyle(.white)
      }
      .offset(y: -12)
    }
    .contentShape(.rect)
    .onTapGesture { finish() }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Owlfolio")
    .accessibilityAddTraits(.isButton)
    .accessibilityHint("Skips the intro")
    .task {
      try? await Task.sleep(for: .seconds(0.7))
      finish()
    }
  }

  private func finish() {
    guard !isDone else { return }
    isDone = true
    onFinish()
  }
}
