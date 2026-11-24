import SwiftUI

/// "Follow Live": a switch on a card, the same for the whole portfolio and for one stock, because it's something that
/// stays on, like a setting. Turning it on puts a Live Activity on the Lock Screen and in the Dynamic Island.
struct FollowLiveCard: View {
  var title: LocalizedStringKey = "Follow Live"
  var subtitle: LocalizedStringKey
  @Binding var isOn: Bool
  var showsProBadge = false

  var body: some View {
    Toggle(isOn: $isOn) {
      HStack(spacing: 12) {
        Image(systemName: "dot.radiowaves.left.and.right")
          .font(.headline)
          .foregroundStyle(Palette.buy)
          .frame(width: 36, height: 36)
          .background(Palette.buy.opacity(0.14), in: .circle)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 6) {
            Text(title).font(.headline)
            if showsProBadge { ProBadge() }
          }
          Text(subtitle)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .tint(Palette.buy)
    .padding(16)
    .cardStyle(cornerRadius: 20)
  }
}
