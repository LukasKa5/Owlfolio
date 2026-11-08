import SwiftUI

/// A short confirmation that drops in from the top, like the system's own HUDs, then goes away.
struct ToastOverlay: View {
  var center: ToastCenter

  var body: some View {
    VStack {
      if let toast = center.current {
        Label {
          Text(toast.message)
            .foregroundStyle(.white)
        } icon: {
          Image(systemName: toast.systemImage)
            .foregroundStyle(Brand.mint)
        }
        .font(.subheadline.weight(.semibold))
        .lineLimit(2)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Brand.nightMiddle, in: .capsule)
        .overlay { Capsule().strokeBorder(.white.opacity(0.12)) }
        .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
      }
      Spacer()
    }
    .padding(.top, 6)
    .animation(.snappy, value: center.current)
    .sensoryFeedback(.success, trigger: center.current?.id)
    .allowsHitTesting(false)
  }
}
