import SwiftUI

/// Settings' invitation to Pro, for people who don't have it: the icon's night, its line drifting behind Dippy, and
/// three things they'd get. The whole card is one button.
struct ProAdCard: View {
  var action: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 14) {
        HStack(alignment: .top) {
          VStack(alignment: .leading, spacing: 6) {
            ProBadge()
            Text("Let Dippy watch everything")
              .font(.title2.bold())
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 8)
          LivelyOwl(mood: .calm)
            .frame(width: 66, height: 76)
        }
        VStack(alignment: .leading, spacing: 8) {
          row("bell.badge.fill", "Every smart alert, on every stock")
          row("chart.line.uptrend.xyaxis", "Your odds and your portfolio's risk")
          row("person.3.fill", "The full flock report")
        }
        Text("See Dipwise Pro")
          .font(.headline)
          .foregroundStyle(Palette.onTint)
          .frame(maxWidth: .infinity, minHeight: 48)
          .background(Palette.buy, in: .capsule)
      }
      .padding(18)
      .foregroundStyle(.white)
      .background {
        ZStack {
          Brand.nightMiddle
          TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            Canvas { context, size in
              let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
              var path = Path()
              for x in stride(from: 0, through: size.width, by: 6) {
                let p = x / size.width
                let y = size.height * (0.42 - 0.14 * sin(p * 5 + t * 0.5) - 0.1 * sin(p * 11 - t * 0.3))
                if x == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
              }
              context.stroke(path, with: .color(Palette.buy.opacity(0.22)), lineWidth: 3)
            }
          }
        }
      }
      .clipShape(.rect(cornerRadius: 26, style: .continuous))
      .contentShape(.rect(cornerRadius: 26))
    }
    .buttonStyle(.plain)
    .environment(\.colorScheme, .dark)
    .accessibilityHint("Shows Dipwise Pro")
  }

  private func row(_ image: String, _ title: LocalizedStringKey) -> some View {
    HStack(spacing: 10) {
      Image(systemName: image)
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Palette.buy)
        .frame(width: 22)
        .accessibilityHidden(true)
      Text(title)
        .font(.subheadline.weight(.medium))
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
