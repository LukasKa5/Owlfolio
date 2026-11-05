import SwiftUI

/// The moment someone goes Pro, continuous with the button they just pressed: its green grows from where it was to
/// fill the screen, settles into the app's navy, and the icon's price line draws itself through the dip to a new high,
/// with Dippy at the bottom of the dip. The button comes back in the same place, so they carry straight on into the app.
struct ProWelcomeView: View {
  var onDone: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var fill = 0.0
  @State private var navy = 0.0
  @State private var line = 0.0
  @State private var ping = false
  @State private var owlIn = false
  @State private var hop = 0
  @State private var titleIn = false
  @State private var rowsIn = 0
  @State private var buttonIn = false
  @State private var haptic = 0

  private let rows: [(String, LocalizedStringKey)] = [
    ("bell.badge.fill", "Every smart alert, on every stock"),
    ("chart.line.uptrend.xyaxis", "Your odds and your portfolio's risk"),
    ("person.3.fill", "The full flock report"),
    ("flag.checkered", "Your portfolio vs any ETF or index"),
    ("leaf.circle.fill", "Passive income planner"),
    ("sparkles", "And much more"),
  ]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      ZStack {
        Brand.nightMiddle
          .opacity(navy)
        Circle()
          .fill(Palette.buy)
          .frame(width: 2 * hypot(size.width, size.height), height: 2 * hypot(size.width, size.height))
          .scaleEffect(fill)
          .position(x: size.width / 2, y: size.height - 80)
          .opacity(1 - navy)
        VStack(spacing: 0) {
          Spacer(minLength: 12)
          ZStack {
            WelcomeLine()
              .trim(from: 0, to: line)
              .stroke(Palette.buy, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
              .shadow(color: Palette.buy.opacity(0.6), radius: 10)
            GeometryReader { box in
              let w = box.size.width, h = box.size.height
              ZStack {
                Circle().stroke(Palette.buy.opacity(ping ? 0 : 0.7), lineWidth: 3)
                  .frame(width: ping ? 72 : 14, height: ping ? 72 : 14)
                Circle().fill(.white).frame(width: 12, height: 12)
                  .overlay { Circle().strokeBorder(Palette.buy, lineWidth: 3) }
                  .opacity(line > 0.98 ? 1 : 0)
              }
              .position(x: w * 0.94, y: h * 0.08)
              OwlMark()
                .frame(width: 94, height: 108)
                .scaleEffect(owlIn ? 1 : 0.3, anchor: .bottom)
                .opacity(owlIn ? 1 : 0)
                .owlFlight(trigger: hop, height: 22)
                .position(x: w * 0.42, y: h * 0.8 - 54)
            }
          }
          .frame(height: size.height < 760 ? 120 : 190)
          .padding(.bottom, size.height < 760 ? 10 : 24)
          .accessibilityHidden(true)

          VStack(spacing: 8) {
            Text("You're Pro")
              .font(.largeTitle.bold())
              .foregroundStyle(.white)
            Text("Dippy is watching everything now.")
              .font(.body)
              .foregroundStyle(.white.opacity(0.8))
          }
          .multilineTextAlignment(.center)
          .opacity(titleIn ? 1 : 0)
          .offset(y: titleIn ? 0 : 12)

          VStack(alignment: .leading, spacing: 10) {
            ForEach(rows.indices, id: \.self) { index in
              HStack(spacing: 14) {
                Image(systemName: rows[index].0)
                  .font(.subheadline.weight(.semibold))
                  .foregroundStyle(Palette.buy)
                  .frame(width: 32, height: 32)
                  .background(Palette.buy.opacity(0.14), in: .circle)
                  .accessibilityHidden(true)
                Text(rows[index].1)
                  .font(.body.weight(.medium))
                  .foregroundStyle(.white)
                  .fixedSize(horizontal: false, vertical: true)
              }
              .opacity(rowsIn > index ? 1 : 0)
              .offset(y: rowsIn > index ? 0 : 10)
            }
          }
          .frame(maxWidth: 340, alignment: .leading)
          .padding(.top, 20)
          .padding(.horizontal, 24)
          Spacer(minLength: 12)
          // Pro already follows the Apple Account to every device. Signing in also ties it to a Dipwise account, in
          // one tap and only if they want to, the way the best subscription apps offer it right after buying.
          if AccountStore.shared.account == nil {
            VStack(spacing: 8) {
              Text("Keep Pro with your Dipwise account too")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.82))
              SignInButtons(isOnDark: true)
                .frame(maxWidth: 360)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 10)
            .opacity(buttonIn ? 1 : 0)
          }
          Button(action: onDone) {
            Text("Continue")
              .font(.headline)
              .foregroundStyle(Palette.onTint)
              .frame(maxWidth: 516, minHeight: 54)
              .background(Palette.buy, in: .capsule)
          }
          .buttonStyle(.plain)
          .padding(.horizontal, 22)
          .padding(.bottom, 12)
          .opacity(buttonIn ? 1 : 0)
          .scaleEffect(buttonIn ? 1 : 0.94)
        }
        .opacity(navy)
      }
      .frame(width: size.width, height: size.height)
    }
    .ignoresSafeArea(.container, edges: .top)
    .background(Color.clear)
    .environment(\.colorScheme, .dark)
    .sensoryFeedback(.impact(weight: .light), trigger: rowsIn)
    .sensoryFeedback(.success, trigger: haptic)
    .accessibilityElement(children: .contain)
    .task { await play() }
  }

  private func play() async {
    if reduceMotion {
      fill = 1; navy = 1; line = 1; owlIn = true; titleIn = true; rowsIn = rows.count; buttonIn = true; haptic += 1
      return
    }
    withAnimation(.smooth(duration: 0.55)) { fill = 1 }
    try? await Task.sleep(for: .seconds(0.4))
    withAnimation(.smooth(duration: 0.5)) { navy = 1 }
    try? await Task.sleep(for: .seconds(0.2))
    withAnimation(.easeInOut(duration: 0.9)) { line = 1 }
    try? await Task.sleep(for: .seconds(0.35))
    withAnimation(.bouncy(duration: 0.5)) { owlIn = true }
    try? await Task.sleep(for: .seconds(0.55))
    haptic += 1
    hop += 1
    withAnimation(.easeOut(duration: 0.8)) { ping = true }
    withAnimation(.smooth(duration: 0.5)) { titleIn = true }
    try? await Task.sleep(for: .seconds(0.3))
    for index in rows.indices {
      withAnimation(.smooth(duration: 0.4)) { rowsIn = index + 1 }
      try? await Task.sleep(for: .seconds(0.14))
    }
    withAnimation(.spring(duration: 0.45, bounce: 0.2)) { buttonIn = true }
  }
}

/// The icon's line: calm, down through the dip, and up to a new high.
private struct WelcomeLine: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      let w = rect.width, h = rect.height
      path.move(to: CGPoint(x: -8, y: h * 0.36))
      path.addCurve(to: CGPoint(x: w * 0.42, y: h * 0.8), control1: CGPoint(x: w * 0.14, y: h * 0.38), control2: CGPoint(x: w * 0.26, y: h * 0.82))
      path.addCurve(to: CGPoint(x: w * 0.94, y: h * 0.08), control1: CGPoint(x: w * 0.62, y: h * 0.78), control2: CGPoint(x: w * 0.78, y: h * 0.1))
    }
  }
}
