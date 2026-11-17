import SwiftUI

/// What a Flock card shows while its data is on the way: a spinner for a moment, then, if nothing came, a plain
/// message that says so and a way to try again, never a spinner that turns forever.
struct FlockLoadingState: View {
  var minHeight: CGFloat = 100
  var retry: () async -> Void

  @State private var timedOut = false
  @State private var attempt = 0

  var body: some View {
    Group {
      if timedOut {
        VStack(spacing: 10) {
          Image(systemName: "wifi.exclamationmark")
            .font(.title2)
            .foregroundStyle(Palette.secondaryText)
            .accessibilityHidden(true)
          Text("The flock couldn't be loaded")
            .font(.headline)
          Text("Check your connection. Everything else in Owlfolio works as usual.")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
          Button("Try Again", systemImage: "arrow.clockwise") {
            timedOut = false
            attempt += 1
          }
          .font(.subheadline.weight(.semibold))
          .buttonStyle(.bordered)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .cardStyle()
      } else {
        ProgressView()
          .frame(maxWidth: .infinity, minHeight: minHeight)
          .accessibilityLabel("Loading the flock")
      }
    }
    .task(id: attempt) {
      if attempt > 0 { await retry() }
      try? await Task.sleep(for: .seconds(8))
      withAnimation(.smooth) { timedOut = true }
    }
  }
}
