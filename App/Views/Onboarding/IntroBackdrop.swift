import SwiftUI

/// The header video's world behind the intro, living through the same day as the App Store images: sunrise on the
/// first step, the low sun crossing the sky as the steps go on, sunset, then the full moon rising for the last steps,
/// as seen looking south (east on the left). `progress` runs from 0 on the first step to 1 on the last.
struct IntroBackdrop: View {
  var progress: Double = 1

  var body: some View {
    IntroSky(progress: progress)
      .ignoresSafeArea()
      .accessibilityHidden(true)
  }
}

/// Everything is worked out from one animatable number, so moving between steps glides the sky, the light and the
/// sun or moon together.
private struct IntroSky: View, Animatable {
  var progress: Double
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  /// How dark the sky is at each step, the same moments as the App Store images: sunrise (image 1), morning, midday,
  /// the afternoon alert, sunset with the full moon rising (the Flock), dusk, and night for "Sleep well".
  private var darkness: Double {
    let keys: [(Double, Double)] = [(0, 0.38), (1 / 6, 0.08), (2 / 6, 0.02), (3 / 6, 0.06), (4 / 6, 0.55), (5 / 6, 0.82), (1, 1)]
    for (a, b) in zip(keys, keys.dropFirst()) where progress <= b.0 {
      let t = (progress - a.0) / (b.0 - a.0)
      return a.1 + (b.1 - a.1) * t * t * (3 - 2 * t)
    }
    return 1
  }

  // The header video's three skies, exactly as the App Store images draw them: (position, color) stops.
  private typealias Stops = [(Double, SIMD3<Double>)]
  private static let day: Stops = [(0, [18, 78, 112]), (0.45, [32, 114, 144]), (0.78, [70, 168, 168]), (1, [96, 192, 176])]
  private static let dusk: Stops = [(0, [26, 38, 78]), (0.4, [96, 74, 120]), (0.7, [222, 130, 108]), (1, [246, 176, 120])]
  private static let night: Stops = [(0, [10, 26, 44]), (0.45, [20, 58, 82]), (0.72, [30, 80, 104]), (1, [10, 28, 44])]

  private static func color(_ stops: Stops, at t: Double) -> SIMD3<Double> {
    for (a, b) in zip(stops, stops.dropFirst()) where t <= b.0 {
      return a.1 + (b.1 - a.1) * ((t - a.0) / (b.0 - a.0))
    }
    return stops[stops.count - 1].1
  }

  private static let samples: [Double] = (0...12).map { Double($0) / 12 }

  private var stops: [Gradient.Stop] {
    let d = darkness
    return Self.samples.map { t in
      let day = Self.color(Self.day, at: t), dusk = Self.color(Self.dusk, at: t), night = Self.color(Self.night, at: t)
      let c = d <= 0.5 ? day + (dusk - day) * (d * 2) : dusk + (night - dusk) * (d * 2 - 1)
      return .init(color: Color(red: c.x / 255, green: c.y / 255, blue: c.z / 255), location: t)
    }
  }

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let d = darkness
      ZStack(alignment: .bottom) {
        LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
        Canvas { context, size in
          var y: CGFloat = size.height * 0.12
          while y < size.height {
            context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.7)), with: .color(Color(red: 0.63, green: 0.82, blue: 0.9).opacity(0.06)))
            y += size.height * 0.12
          }
          // Stars come out once it's properly dark; the same stars on every launch.
          let stars = max(0, min(1, (d - 0.5) / 0.4))
          guard stars > 0 else { return }
          var seed: UInt64 = 19
          func next() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
          }
          for _ in 0..<60 {
            let x = next() * size.width, y = next() * size.height * 0.62, r = 0.7 + next() * 0.9
            context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                         with: .color(.white.opacity((0.25 + next() * 0.4) * stars)))
          }
        }
        light(in: size)
        forest(darkness: d)
      }
    }
  }

  /// The sun until it sets, then the full moon rising opposite it: one of them in the sky, on a low winter arc.
  @ViewBuilder private func light(in size: CGSize) -> some View {
    let sun = progress / 0.69
    let moon = (progress - 0.74) / 0.42
    ZStack {
      if sun <= 1.04 { celestial(at: sun, in: size, isSun: true) }
      if moon >= 0 { celestial(at: moon, in: size, isSun: false) }
    }
  }

  private func celestial(at p: Double, in size: CGSize, isSun: Bool) -> some View {
    // A low winter arc just above the treeline, below the steps' cards, so it never shines through them.
    let r = min(size.width, size.height) * (isSun ? 0.06 : 0.05)
    let x = size.width * (0.5 - 0.44 * cos(.pi * p))
    // The App Store images' low winter arc: up from the trees on the left, across, down into them on the right.
    let y = size.height * 0.87 - sin(.pi * p) * size.height * 0.12
    let low = 1 - min(1, sin(.pi * max(0, min(1, p))) / 0.45)
    let disc = isSun ? Color(red: 1, green: (248 - 50 * low) / 255, blue: (226 - 110 * low) / 255)
                     : Color(red: 1, green: 0.96, blue: 0.84)
    return ZStack {
      Circle().fill(disc.opacity(isSun ? 0.35 : 0.25)).frame(width: r * 4, height: r * 4).blur(radius: r)
      Circle().fill(disc).frame(width: r * 2, height: r * 2)
      if !isSun {
        Circle().fill(Color(red: 0.9, green: 0.84, blue: 0.68)).frame(width: r * 0.5).offset(x: -r * 0.3, y: -r * 0.2)
        Circle().fill(Color(red: 0.9, green: 0.84, blue: 0.68)).frame(width: r * 0.32).offset(x: r * 0.35, y: r * 0.3)
      }
    }
    .position(x: x, y: y)
  }

  /// The forest in the header's day, dusk and night tints, blended the way the sky is.
  private func forest(darkness d: Double) -> some View {
    ZStack {
      tree("IntroForestDay").opacity(d <= 0.5 ? 1 : 0)
      tree("IntroForestDusk").opacity(d <= 0.5 ? d * 2 : 2 - d * 2)
      tree("IntroForest").opacity(d <= 0.5 ? 0 : d * 2 - 1)
    }
  }

  /// The forest along the bottom, never more than a quarter of the screen, so a wide Mac window keeps its sky.
  private func tree(_ name: String) -> some View {
    GeometryReader { geometry in
      let height = min(geometry.size.width * 679 / 2400, geometry.size.height * 0.26)
      Image(name)
        .resizable()
        .scaledToFill()
        .frame(width: geometry.size.width, height: height, alignment: .top)
        .clipped()
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
  }
}
