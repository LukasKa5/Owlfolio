import SwiftUI

/// The header video's world behind the intro, living through the same day as the App Store images: sunrise on the
/// first step, the low sun crossing the sky as the steps go on, sunset, then the full moon rising for the last steps,
/// as seen looking south (east on the left). The sky's colors and its orange glow come from where the sun is, the
/// same model as the video and the store images. `progress` runs from 0 on the first step to 1 on the last.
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
/// When the moon first rose in this intro; shared by every sky the intro draws.
@MainActor
enum IntroMoonClock {
  private static var risen: Date?
  static var start: Date {
    if let risen { return risen }
    let now = Date.now
    risen = now
    return now
  }
}

private struct IntroSky: View, Animatable {
  var progress: Double
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  // The sky comes from the sun alone, exactly as Marketing/ScreenshotStudio/sky.py draws the header video and the
  // App Store images: its colors follow how high the sun stands over the treeline, and the orange of sunrise and
  // sunset glows around where the sun is, lingering on that side after it sets.

  /// The sun's place on its arc, 0 rising on the left to 1 setting on the right; it sets a little after step 5.
  private var sunArc: Double { progress / 0.69 }

  /// How high the sun stands, on the header video's curve: 0.8 at noon, 0 on the treeline, then on down through dusk
  /// to full night (-0.5) over the steps after sunset, without a jump anywhere.
  private var altitude: Double {
    let p = sunArc
    if p <= 1 { return Self.peak * sin(.pi * max(0, p)) }
    return -Self.peak * sin(.pi * min(0.5, (p - 1) * 0.55))
  }

  private static let peak = 0.8, fullDay = 0.6, fullNight = -0.5

  private static func smooth(_ x: Double) -> Double {
    let x = min(1, max(0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)
  }

  /// 0 day, 0.5 the sun on the treeline, 1 night.
  private static func darkness(_ a: Double) -> Double {
    if a >= 0 { return 0.5 * pow(1 - min(1, a / fullDay), 2) }
    return 0.5 + 0.5 * smooth(a / fullNight)
  }

  /// How strong the sun's orange is: full as it touches the trees, easing in through golden hour and out through dusk.
  private static func glow(_ a: Double) -> Double { exp(-pow((a + 0.04) / 0.28, 2)) }

  /// How amber the sun's disc is: 0 high up, 1 on the treeline.
  private static func warmth(_ a: Double) -> Double { 1 - smooth(a / fullDay) }

  private var darkness: Double { Self.darkness(altitude) }

  // The three skies, the same stops as sky.py: (position, color).
  private typealias Stops = [(Double, SIMD3<Double>)]
  private static let day: Stops = [(0, [18, 78, 112]), (0.45, [32, 114, 144]), (0.78, [70, 168, 168]), (1, [96, 192, 176])]
  private static let dusk: Stops = [(0, [26, 38, 78]), (0.4, [78, 66, 116]), (0.7, [150, 98, 132]), (1, [186, 122, 134])]
  private static let night: Stops = [(0, [10, 26, 44]), (0.45, [20, 58, 82]), (0.72, [30, 80, 104]), (1, [10, 28, 44])]
  private static let glowCore: SIMD3<Double> = [255, 150, 72]   // the amber of Dippy's eyes
  private static let glowEdge: SIMD3<Double> = [238, 118, 112]  // coral further out

  private static func color(_ stops: Stops, at t: Double) -> SIMD3<Double> {
    for (a, b) in zip(stops, stops.dropFirst()) where t <= b.0 {
      return a.1 + (b.1 - a.1) * ((t - a.0) / (b.0 - a.0))
    }
    return stops[stops.count - 1].1
  }

  private static func rgb(_ c: SIMD3<Double>, _ opacity: Double = 1) -> Color {
    Color(red: c.x / 255, green: c.y / 255, blue: c.z / 255).opacity(opacity)
  }

  private static let samples: [Double] = (0...12).map { Double($0) / 12 }

  private var stops: [Gradient.Stop] {
    let d = darkness
    return Self.samples.map { t in
      let day = Self.color(Self.day, at: t), dusk = Self.color(Self.dusk, at: t), night = Self.color(Self.night, at: t)
      let c = d <= 0.5 ? day + (dusk - day) * (d * 2) : dusk + (night - dusk) * (d * 2 - 1)
      return .init(color: Self.rgb(c), location: t)
    }
  }

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let d = darkness
      ZStack(alignment: .bottom) {
        LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
        sunGlow(in: size)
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

  /// The forest's height, never more than a quarter of the screen, so a wide Mac window keeps its sky.
  private static func forestHeight(in size: CGSize) -> CGFloat {
    min(size.width * 679 / 2400, size.height * 0.26)
  }

  /// Where the sun goes behind the trees: just under the tallest firs' tips, so a low sun shows above the buttons.
  private static func treeline(in size: CGSize) -> CGFloat {
    size.height - forestHeight(in: size) * 0.8
  }

  /// A body's place on the low winter arc, as in the header video: up from the trees on the left, across, down into
  /// them on the right. It moves sideways at one steady pace, like the real sun, so it sinks at a slant as it sets
  /// instead of stopping and dropping straight down.
  private static func position(at p: Double, in size: CGSize) -> CGPoint {
    let x = size.width * (0.08 + 0.84 * p)
    // Past rising and setting it keeps going, below the trees, so it sinks out of sight instead of vanishing.
    let y = treeline(in: size) - Self.peak * sin(.pi * min(1.5, max(-0.5, p))) * size.height * 0.175
    return CGPoint(x: x, y: y)
  }

  /// The orange of sunrise and sunset, around the place on the treeline where the sun is (or just went down).
  private func sunGlow(in size: CGSize) -> some View {
    let strength = Self.glow(altitude)
    let center = CGPoint(x: Self.position(at: min(sunArc, 1), in: size).x, y: Self.treeline(in: size))
    let rx = max(size.width, size.height * 0.6) * 0.62, ry = center.y * 0.78
    // The same falloff as sky.py, sampled into a radial gradient that's stretched into an ellipse.
    let stops: [Gradient.Stop] = (0...24).map { i in
      let d = 3 * Double(i) / 24, d2 = d * d
      let near = exp(-d2 * 2.2), wide = exp(-d2 * 0.55)
      let alpha = min(0.95, (0.92 * near + 0.38 * wide) * strength)
      let c = Self.glowEdge + (Self.glowCore - Self.glowEdge) * min(1, near)
      return .init(color: Self.rgb(c, alpha), location: Double(i) / 24)
    }
    return Canvas { context, _ in
      guard strength > 0.004 else { return }
      context.translateBy(x: center.x, y: center.y)
      context.scaleBy(x: rx, y: ry)
      context.fill(Path(ellipseIn: CGRect(x: -3, y: -3, width: 6, height: 6)),
                   with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: 3))
    }
  }

  /// The sun until it sets, then the full moon rising opposite it: one of them in the sky, on a low winter arc.
  @ViewBuilder private func light(in size: CGSize) -> some View {
    let moon = (progress - 0.74) / 0.42
    ZStack {
      if sunArc <= 1.2 { celestial(at: sunArc, in: size, isSun: true) }
      if moon >= 0 {
        // Like the header video, the moon never stands still: it keeps climbing slowly along its arc.
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
          // One clock for every intro sky, so the moon carries on exactly where the screen before left it, including
          // on the last page, which draws its own sky.
          let drift = reduceMotion ? 0 : min(0.3, timeline.date.timeIntervalSince(IntroMoonClock.start) * 0.005)
          celestial(at: moon + drift, in: size, isSun: false)
        }
      }
    }
  }

  private func celestial(at p: Double, in size: CGSize, isSun: Bool) -> some View {
    // Below the steps' cards, so it never shines through them.
    let r = min(size.width, size.height) * (isSun ? 0.06 : 0.05)
    let point = Self.position(at: p, in: size)
    // sky.py's sun: a bright warm white high up, deep amber on the treeline; the moon stays cream.
    let w = Self.warmth(altitude)
    let disc = isSun ? Self.rgb([255, 253 - 77 * w, 238 - 154 * w]) : Color(red: 1, green: 0.96, blue: 0.84)
    let halo = isSun ? Self.rgb([255, 240 - 84 * w, 170 - 104 * w]) : Color(red: 1, green: 0.96, blue: 0.84)
    return ZStack {
      if isSun {
        Circle().fill(halo.opacity(0.28)).frame(width: r * 10, height: r * 10).blur(radius: r * 2.2)
        Circle().fill(halo.opacity(0.75)).frame(width: r * 3.8, height: r * 3.8).blur(radius: r * 0.75)
      } else {
        Circle().fill(halo.opacity(0.25)).frame(width: r * 4, height: r * 4).blur(radius: r)
      }
      Circle().fill(disc).frame(width: r * 2, height: r * 2)
      if !isSun {
        Circle().fill(Color(red: 0.9, green: 0.84, blue: 0.68)).frame(width: r * 0.5).offset(x: -r * 0.3, y: -r * 0.2)
        Circle().fill(Color(red: 0.9, green: 0.84, blue: 0.68)).frame(width: r * 0.32).offset(x: r * 0.35, y: r * 0.3)
      }
    }
    .position(point)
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
      let height = Self.forestHeight(in: geometry.size)
      Image(name)
        .resizable()
        .scaledToFill()
        .frame(width: geometry.size.width, height: height, alignment: .top)
        .clipped()
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
  }
}
