import SwiftUI

/// The App Store images' world behind the intro: the icon's navy night, faint lines and stars, and Dippy's forest along
/// the bottom, so the first minute in the app looks exactly like the page people installed it from.
struct IntroBackdrop: View {
  var body: some View {
    ZStack(alignment: .bottom) {
      LinearGradient(stops: [.init(color: Brand.nightTop, location: 0), .init(color: Brand.nightMiddle, location: 0.55),
                             .init(color: Brand.nightBottom, location: 1)],
                     startPoint: .top, endPoint: .bottom)
      Canvas { context, size in
        // The store's faint horizontal lines.
        var y: CGFloat = size.height * 0.06
        while y < size.height {
          context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.7)), with: .color(Color(red: 0.63, green: 0.82, blue: 0.9).opacity(0.055)))
          y += 44
        }
        // The same stars on every launch.
        var seed: UInt64 = 19
        func next() -> CGFloat {
          seed = seed &* 6364136223846793005 &+ 1442695040888963407
          return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
        }
        for _ in 0..<60 {
          let x = next() * size.width, y = next() * size.height * 0.62, r = 0.7 + next() * 0.9
          context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.25 + next() * 0.4)))
        }
      }
      Image("IntroForest")
        .resizable()
        .scaledToFit()
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
    .ignoresSafeArea()
    .accessibilityHidden(true)
  }
}
