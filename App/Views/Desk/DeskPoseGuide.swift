import SwiftUI

/// Shown when Desk Mode is asked for while iPhone Duo lies flat or closed: how to stand it, drawn as the phone itself,
/// folding into a tent. Desk Mode opens by itself the moment the phone stands that way.
struct DeskPoseGuide: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var fold = 0.0

  var body: some View {
    VStack(spacing: 28) {
      Spacer(minLength: 0)
      ZStack(alignment: .bottom) {
        // The desk.
        Capsule().fill(.white.opacity(0.12)).frame(width: 260, height: 6).offset(y: 3)
        HStack(spacing: 0) {
          panel(screen: false)
            .rotation3DEffect(.degrees(-62 * fold), axis: (x: 0, y: 1, z: 0), anchor: .trailing, perspective: 0.5)
          panel(screen: true)
            .rotation3DEffect(.degrees(62 * fold), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.5)
        }
        .rotation3DEffect(.degrees(58), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
      }
      .frame(height: 220)
      .accessibilityHidden(true)

      VStack(spacing: 10) {
        Text("Stand your iPhone Duo up")
          .font(.title2.bold())
        Text("Open it partway and set it on a table like a little tent, with the outer screen facing you. Desk Mode starts on its own.")
          .font(.body)
          .foregroundStyle(.white.opacity(0.82))
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 28)
      Spacer(minLength: 0)
      Button("Got It") { dismiss() }
        .buttonStyle(.dipwisePrimary)
        .tint(Palette.buy)
        .padding(.horizontal, 28)
        .padding(.bottom, 12)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Brand.nightMiddle.ignoresSafeArea())
    .task {
      guard !reduceMotion else { fold = 1; return }
      while !Task.isCancelled {
        withAnimation(.smooth(duration: 1.4)) { fold = 1 }
        try? await Task.sleep(for: .seconds(2.6))
        withAnimation(.smooth(duration: 1.0)) { fold = 0 }
        try? await Task.sleep(for: .seconds(1.4))
      }
    }
  }

  private func panel(screen: Bool) -> some View {
    RoundedRectangle(cornerRadius: 14, style: .continuous)
      .fill(screen ? AnyShapeStyle(Brand.nightTop) : AnyShapeStyle(Color(white: 0.2)))
      .overlay {
        RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 2)
      }
      .overlay {
        if screen {
          VStack(spacing: 6) {
            Capsule().fill(Palette.buy).frame(width: 60, height: 6)
            Capsule().fill(.white.opacity(0.5)).frame(width: 80, height: 5)
            Capsule().fill(.white.opacity(0.5)).frame(width: 50, height: 5)
          }
        }
      }
      .frame(width: 120, height: 160)
  }
}
