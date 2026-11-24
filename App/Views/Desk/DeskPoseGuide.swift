import SwiftUI

/// Shown when Desk Mode is asked for while iPhone Duo is closed in portrait or lying open: the real phone, first as
/// it's held now, then turning sideways and standing up as a tent with Desk Mode on its outer display. Desk Mode opens
/// by itself the moment the phone stands that way.
struct DeskPoseGuide: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var open = 0.0
  @State private var turn = 0.0

  var body: some View {
    NavigationStack {
      Group {
    VStack(spacing: 0) {
      Spacer(minLength: 12)
      DuoTent3D(open: open, turn: turn, width: 300)
        .frame(height: 300)
        .accessibilityElement()
        .accessibilityLabel("iPhone Duo opening partway and standing like a tent, with Desk Mode on its outer display")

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
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
    }
      }
      .dipwiseSheetBars()
    }
    // In a dark sheet, so the green is the same mint as every other dark Dipwise sheet.
    .environment(\.colorScheme, .dark)
    .dipwiseNavySheet()
    .task {
      guard !reduceMotion else { open = 1; turn = 28; return }
      while !Task.isCancelled {
        // Closed and facing you, then it opens like a tent while turning so you see its shape.
        open = 0
        turn = 0
        try? await Task.sleep(for: .seconds(1.2))
        withAnimation(.spring(duration: 1.6, bounce: 0.15)) {
          open = 1
          turn = 28
        }
        try? await Task.sleep(for: .seconds(3.4))
        withAnimation(.smooth(duration: 0.9)) {
          open = 0
          turn = 0
        }
        try? await Task.sleep(for: .seconds(1.0))
      }
    }
  }
}
