import SwiftUI

/// Shown when Desk Mode is asked for while iPhone Duo is closed in portrait or lying open: the real phone, first as
/// it's held now, then turning sideways and standing up as a tent with Desk Mode on its outer display. Desk Mode opens
/// by itself the moment the phone stands that way.
struct DeskPoseGuide: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// 0: closed in the hand. 1: turning. 2: standing as a tent.
  @State private var stage = 0

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 12)
      ZStack {
        Image("DuoClosed")
          .resizable()
          .scaledToFit()
          .frame(height: 300)
          .rotationEffect(.degrees(stage == 0 ? 0 : -90))
          .scaleEffect(stage == 0 ? 1 : 0.8)
          .opacity(stage == 2 ? 0 : 1)
        Image("DuoTent")
          .resizable()
          .scaledToFit()
          .frame(maxWidth: 380, maxHeight: 280)
          .scaleEffect(stage == 2 ? 1 : 0.86, anchor: .bottom)
          .offset(y: stage == 2 ? 0 : 30)
          .opacity(stage == 2 ? 1 : 0)
      }
      .frame(height: 320)
      .accessibilityElement()
      .accessibilityLabel("iPhone Duo standing partly open like a tent, with Desk Mode on its outer display")

      VStack(spacing: 10) {
        Text("Stand your iPhone Duo up")
          .font(.title2.bold())
        Text("Open it partway and set it on a table like a little tent, with the outer screen facing you. Desk Mode starts on its own.")
          .font(.body)
          .foregroundStyle(.white.opacity(0.85))
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 28)
      .padding(.top, 20)
      Spacer(minLength: 12)

      // The same full-width button as at the bottom of every Dipwise sheet.
      Button {
        dismiss()
      } label: {
        Text("Got It")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 6)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(Palette.buy)
      .foregroundStyle(Brand.owlInk)
      .padding(.horizontal, 22)
      .padding(.bottom, 16)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Brand.nightMiddle.ignoresSafeArea())
    .task {
      guard !reduceMotion else { stage = 2; return }
      while !Task.isCancelled {
        stage = 0
        try? await Task.sleep(for: .seconds(1.4))
        withAnimation(.smooth(duration: 0.7)) { stage = 1 }
        try? await Task.sleep(for: .seconds(0.55))
        withAnimation(.spring(duration: 0.7, bounce: 0.2)) { stage = 2 }
        try? await Task.sleep(for: .seconds(3.2))
        withAnimation(.smooth(duration: 0.4)) { stage = 0 }
        try? await Task.sleep(for: .seconds(0.4))
      }
    }
  }
}
