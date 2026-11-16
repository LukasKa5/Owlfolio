import QuartzCore
import SwiftUI

/// iPhone Duo in 3D, built from its two real halves hinged along the top edge. `open` swings the back half away and
/// leans the front half toward you until the phone stands like a tent; `turn` rotates the whole phone so its depth
/// shows. Each half gets its own full 3D transform around the shared hinge, so the shape is true from every angle.
struct DuoTent3D: View, Animatable {
  /// 0 closed, 1 standing as a tent.
  var open: Double
  /// How far the phone is turned to the side, in degrees.
  var turn: Double
  var width: CGFloat = 300

  /// Every frame of the swing is drawn, not just the start and the end.
  var animatableData: AnimatablePair<Double, Double> {
    get { AnimatablePair(open, turn) }
    set {
      open = newValue.first
      turn = newValue.second
    }
  }

  private var size: CGSize { CGSize(width: width, height: width * 900 / 1255) }
  /// Each half leans this far from upright when the tent stands.
  private var lean: Double { 32 * open }

  var body: some View {
    ZStack(alignment: .top) {
      // The desk under the tent: the shadow widens as the halves spread.
      Ellipse()
        .fill(.black.opacity(0.35 * open))
        .frame(width: size.width * (0.9 + 0.25 * open), height: size.height * 0.5 * open + 2)
        .blur(radius: 18)
        .offset(y: size.height * cos(lean * .pi / 180) - size.height * 0.2 * open)

      Image("DuoBack")
        .resizable()
        .frame(width: size.width, height: size.height)
        .brightness(-0.12 * open)
        .projectionEffect(transform(pitch: -lean))
      // Each half is a solid slab, not a sheet: its titanium edge built up in thin layers toward the inside.
      slab(pitch: -lean, inward: 1, shade: -0.18)
      slab(pitch: lean, inward: -1, shade: -0.05)
      Image("DuoFront")
        .resizable()
        .frame(width: size.width, height: size.height)
        .projectionEffect(transform(pitch: lean))
    }
    .frame(width: size.width, height: size.height * 1.15, alignment: .top)
  }

  /// How thick one half is, as a share of its height: about 4.5 mm on a 7.6-inch device folded in half.
  private var thickness: CGFloat { size.height * 0.034 }

  private func slab(pitch: Double, inward: CGFloat, shade: Double) -> some View {
    ZStack {
      // Farther layers first, so nearer ones draw over them.
      ForEach(inward > 0 ? Array(1...10) : Array((1...10).reversed()), id: \.self) { layer in
        RoundedRectangle(cornerRadius: size.width * 0.055, style: .continuous)
          .fill(LinearGradient(colors: [Color(white: 0.78), Color(white: 0.62), Color(white: 0.72)], startPoint: .top, endPoint: .bottom))
          .frame(width: size.width, height: size.height)
          .brightness(shade - Double(layer) * 0.008)
          .projectionEffect(transform(pitch: pitch, depth: inward * thickness * CGFloat(layer) / 10))
      }
    }
    .accessibilityHidden(true)
  }

  /// Around the hinge (the top edge): pitch tilts the half, turn rotates the whole phone, with real perspective.
  /// Positive pitch swings a half's bottom edge toward the viewer: the front half's foot comes forward, so its screen
  /// leans back like a picture frame; the back half's foot goes away from the viewer, behind it. The camera looks down a
  /// little, as at a phone standing on a desk.
  private func transform(pitch: Double, depth: CGFloat = 0) -> ProjectionTransform {
    var t = CATransform3DIdentity
    t.m34 = -1 / 800
    t = CATransform3DTranslate(t, size.width / 2, 0, 0)
    t = CATransform3DRotate(t, (14 * open) * .pi / 180, 1, 0, 0)
    t = CATransform3DRotate(t, turn * .pi / 180, 0, 1, 0)
    t = CATransform3DRotate(t, pitch * .pi / 180, 1, 0, 0)
    t = CATransform3DTranslate(t, -size.width / 2, 0, depth)
    return ProjectionTransform(t)
  }
}
