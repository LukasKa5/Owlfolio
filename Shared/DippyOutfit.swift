import SwiftUI

/// What Dippy wears. Every achievement awards an outfit, the top hat comes with Pro, and Pro members can also wear
/// their country's cap. Outfits are worn from the Achievements and shown everywhere Dippy appears: the app, the
/// widgets, and Apple Watch. Dippy himself never changes underneath.
enum DippyOutfit: String, CaseIterable, Identifiable, Codable {
  case none
  case bowTie
  case captainCap
  case hardHat
  case beanie
  case headphones
  case partyHat
  case pocketWatch
  case flockCap
  case beret
  case bankerVisor
  case crown
  case graduationCap
  case topHat
  case flagUS, flagCA, flagBR, flagGB, flagDE, flagFR, flagIT, flagES, flagNL, flagCH, flagPL, flagCZ, flagSK, flagJP, flagKR

  var id: Self { self }

  var title: String {
    switch self {
    case .none: String(localized: "Just Dippy")
    case .bowTie: String(localized: "Bow Tie")
    case .captainCap: String(localized: "Captain's Cap")
    case .hardHat: String(localized: "Hard Hat")
    case .beanie: String(localized: "Beanie")
    case .headphones: String(localized: "Explorer's Hat")
    case .partyHat: String(localized: "Party Hat")
    case .pocketWatch: String(localized: "Pocket Watch")
    case .flockCap: String(localized: "Flock Scarf")
    case .beret: String(localized: "Writer's Beret")
    case .bankerVisor: String(localized: "Gardener's Hat")
    case .crown: String(localized: "Crown")
    case .graduationCap: String(localized: "Graduation Cap")
    case .topHat: String(localized: "Top Hat")
    default: flag.map { Locale.current.localizedString(forRegionCode: $0.region) ?? $0.region } ?? ""
    }
  }

  /// The achievement that unlocks it: every achievement awards one. The top hat is Pro's; country caps come with Pro too.
  var achievementID: String? {
    switch self {
    case .bowTie: "first-plan"
    case .captainCap: "full-plan"
    case .hardHat: "toolkit"
    case .beanie: "streak-7"
    case .headphones: "diversified"
    case .partyHat: "dip-catcher"
    case .pocketWatch: "patient"
    case .flockCap: "flock-voice"
    case .beret: "journal"
    case .bankerVisor: "income"
    case .crown: "streak-30"
    case .graduationCap: "wise"
    case .topHat: "pro"
    default: nil
    }
  }

  var requiresPro: Bool { self == .topHat || flag != nil }

  /// How far the outfit reaches beyond Dippy himself, in the icon's coordinates, or nil when it stays on him.
  var extent: CGRect? {
    switch self {
    case .captainCap: CGRect(x: 290, y: 166, width: 444, height: 1)
    case .hardHat: CGRect(x: 288, y: 138, width: 448, height: 1)
    case .beanie: CGRect(x: 294, y: 94, width: 436, height: 1)
    case .headphones: CGRect(x: 276, y: 156, width: 472, height: 1)
    case .partyHat: CGRect(x: 316, y: 40, width: 392, height: 1)
    case .beret: CGRect(x: 300, y: 158, width: 434, height: 1)
    case .crown: CGRect(x: 312, y: 158, width: 400, height: 1)
    case .graduationCap: CGRect(x: 296, y: 156, width: 432, height: 1)
    case .topHat: CGRect(x: 306, y: 102, width: 412, height: 1)
    case .bankerVisor: CGRect(x: 260, y: 104, width: 504, height: 1)
    default: flag == nil ? nil : CGRect(x: 318, y: 136, width: 388, height: 1)
    }
  }

  /// The country caps Pro members can wear, one per country. (The cases keep their old names, so saved choices stay.)
  static let flags: [DippyOutfit] = allCases.filter { $0.flag != nil }

  /// The outfit an achievement awards, if any.
  static func reward(for achievementID: String) -> DippyOutfit? {
    allCases.first { $0.achievementID == achievementID }
  }

  static let storageKey = "dippy.outfit"
  private static let key = storageKey

  /// What Dippy wears right now, shared with the widgets and the watch through the App Group.
  static var equipped: DippyOutfit {
    get { AppGroup.defaults.string(forKey: key).flatMap(DippyOutfit.init(rawValue:)) ?? .none }
    set { AppGroup.defaults.set(newValue.rawValue, forKey: key) }
  }
}

extension EnvironmentValues {
  /// Shows Dippy in a specific outfit, like when trying one on in the Wardrobe. Nil uses the equipped one.
  @Entry var dippyOutfit: DippyOutfit? = nil
}

// MARK: - Drawing

extension DippyOutfit {
  /// The line a hat rests on: just under the curve of Dippy's head, from past one ear tuft to past the other, so a hat
  /// covers both tufts and sits on him instead of sinking between them. `lift` raises it, for a band or a brim.
  static func addSeat(to path: inout Path, left: CGFloat, right: CGFloat, lift: CGFloat = 0, reversed: Bool = false) {
    let (from, to) = reversed ? (right, left) : (left, right)
    let start = CGPoint(x: from, y: 298 - lift), end = CGPoint(x: to, y: 298 - lift)
    let middle = CGPoint(x: 512, y: 364 - lift)
    if path.isEmpty { path.move(to: start) } else { path.addLine(to: start) }
    let pull: (CGFloat) -> CGFloat = { 512 + ($0 - 512) * 0.64 }
    path.addCurve(to: middle, control1: CGPoint(x: pull(from), y: start.y + (middle.y - start.y) * 0.5),
                  control2: CGPoint(x: 512 + (from - 512) * 0.34, y: middle.y))
    path.addCurve(to: end, control1: CGPoint(x: 512 + (to - 512) * 0.34, y: middle.y),
                  control2: CGPoint(x: pull(to), y: end.y + (middle.y - end.y) * 0.5))
  }

  /// A band or brim along the seat, as one rounded stroke.
  static func band(in context: inout GraphicsContext, left: CGFloat, right: CGFloat, lift: CGFloat, width: CGFloat, color: Color) {
    var path = Path()
    addSeat(to: &path, left: left, right: right, lift: lift)
    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
  }

  /// Draws the outfit in the icon's coordinates, on top of Dippy. `body` is his outline, for clipping.
  func draw(in context: inout GraphicsContext, body: Path) {
    let ink = Brand.owlInk
    switch self {
    case .none:
      break

    case .bowTie:
      let left = Path { path in
        path.move(to: CGPoint(x: 512, y: 604))
        path.addLine(to: CGPoint(x: 448, y: 570))
        path.addLine(to: CGPoint(x: 448, y: 638))
        path.closeSubpath()
      }
      let right = Path { path in
        path.move(to: CGPoint(x: 512, y: 604))
        path.addLine(to: CGPoint(x: 576, y: 570))
        path.addLine(to: CGPoint(x: 576, y: 638))
        path.closeSubpath()
      }
      for side in [left, right] {
        context.fill(side, with: .color(Brand.sell))
        context.stroke(side, with: .color(Brand.sell), style: StrokeStyle(lineWidth: 12, lineJoin: .round))
      }
      context.fill(Path(roundedRect: CGRect(x: 496, y: 588, width: 32, height: 32), cornerRadius: 9), with: .color(Color(red: 0.75, green: 0.15, blue: 0.2)))

    case .beanie:
      let dome = Path { path in
        path.move(to: CGPoint(x: 324, y: 290))
        path.addCurve(to: CGPoint(x: 512, y: 132), control1: CGPoint(x: 324, y: 186), control2: CGPoint(x: 412, y: 132))
        path.addCurve(to: CGPoint(x: 700, y: 290), control1: CGPoint(x: 612, y: 132), control2: CGPoint(x: 700, y: 186))
        Self.addSeat(to: &path, left: 324, right: 700, lift: 8, reversed: true)
        path.closeSubpath()
      }
      context.fill(dome, with: .color(Brand.buy))
      // Knit ribs, so it reads as wool.
      var ribs = context
      ribs.clip(to: dome)
      for x in stride(from: CGFloat(352), through: 680, by: 36) {
        ribs.stroke(Path { $0.move(to: CGPoint(x: x, y: 380)); $0.addQuadCurve(to: CGPoint(x: 512 + (x - 512) * 0.35, y: 130), control: CGPoint(x: 512 + (x - 512) * 0.95, y: 200)) },
                    with: .color(Color(red: 0.1, green: 0.75, blue: 0.5)), lineWidth: 5)
      }
      Self.band(in: &context, left: 318, right: 706, lift: 18, width: 46, color: Color(red: 0.04, green: 0.5, blue: 0.32))
      context.fill(Path(ellipseIn: CGRect(x: 478, y: 96, width: 68, height: 68)), with: .color(.white))

    case .headphones:
      // An explorer's hat, khaki with a dark band: for the one who spread out across markets.
      let khaki = Color(red: 0.84, green: 0.74, blue: 0.52)
      let shade = Color(red: 0.68, green: 0.57, blue: 0.36)
      let crown = Path { path in
        path.move(to: CGPoint(x: 400, y: 326))
        path.addLine(to: CGPoint(x: 404, y: 262))
        path.addCurve(to: CGPoint(x: 512, y: 158), control1: CGPoint(x: 406, y: 196), control2: CGPoint(x: 450, y: 158))
        path.addCurve(to: CGPoint(x: 620, y: 262), control1: CGPoint(x: 574, y: 158), control2: CGPoint(x: 618, y: 196))
        path.addLine(to: CGPoint(x: 624, y: 326))
        path.addQuadCurve(to: CGPoint(x: 400, y: 326), control: CGPoint(x: 512, y: 372))
        path.closeSubpath()
      }
      context.fill(crown, with: .color(khaki))
      context.stroke(Path { $0.move(to: CGPoint(x: 512, y: 166)); $0.addQuadCurve(to: CGPoint(x: 500, y: 290), control: CGPoint(x: 490, y: 226)) },
                     with: .color(shade), style: StrokeStyle(lineWidth: 6, lineCap: .round))
      var banded = context
      banded.clip(to: crown)
      Self.band(in: &banded, left: 380, right: 644, lift: 46, width: 30, color: Color(red: 0.36, green: 0.27, blue: 0.16))
      Self.band(in: &context, left: 300, right: 724, lift: 14, width: 46, color: shade)
      Self.band(in: &context, left: 302, right: 722, lift: 14, width: 36, color: khaki)

    case .partyHat:
      // A wide cone over both ear tufts, with a white rim that follows his head.
      let cone = Path { path in
        path.move(to: CGPoint(x: 336, y: 296))
        path.addLine(to: CGPoint(x: 540, y: 76))
        path.addLine(to: CGPoint(x: 688, y: 296))
        DippyOutfit.addSeat(to: &path, left: 336, right: 688, lift: 0, reversed: true)
        path.closeSubpath()
      }
      context.fill(cone, with: .color(Brand.amber))
      var stripes = context
      stripes.clip(to: cone)
      for offset in stride(from: CGFloat(-300), through: 300, by: 64) {
        stripes.stroke(Path { $0.move(to: CGPoint(x: 400 + offset, y: 380)); $0.addLine(to: CGPoint(x: 540 + offset, y: 60)) },
                       with: .color(Brand.sell), lineWidth: 20)
      }
      Self.band(in: &context, left: 332, right: 692, lift: 6, width: 24, color: .white)
      context.fill(Path(ellipseIn: CGRect(x: 508, y: 42, width: 64, height: 64)), with: .color(Brand.buy))

    case .crown:
      // A gold crown that rests on his whole head, points up, band over both ear tufts.
      let gold = Color(red: 0.85, green: 0.55, blue: 0.05)
      let crown = Path { path in
        path.move(to: CGPoint(x: 326, y: 256))
        for point in [(336, 182), (382, 270), (424, 196), (468, 290), (512, 172), (556, 290), (600, 196), (642, 270), (688, 182), (698, 256)] {
          path.addLine(to: CGPoint(x: point.0, y: point.1))
        }
        DippyOutfit.addSeat(to: &path, left: 326, right: 698, lift: 0, reversed: true)
        path.closeSubpath()
      }
      context.fill(crown, with: .color(Brand.amber))
      context.stroke(crown, with: .color(gold), style: StrokeStyle(lineWidth: 8, lineJoin: .round))
      var banded = context
      banded.clip(to: crown)
      Self.band(in: &banded, left: 300, right: 724, lift: 22, width: 40, color: Color(red: 0.95, green: 0.62, blue: 0.08))
      context.fill(Path(ellipseIn: CGRect(x: 494, y: 324, width: 36, height: 36)), with: .color(Brand.sell))
      for x in [CGFloat(418), 606] {
        context.fill(Path(ellipseIn: CGRect(x: x - 13, y: 306, width: 26, height: 26)), with: .color(Brand.buy))
      }
      for point in [CGPoint(x: 336, y: 182), CGPoint(x: 512, y: 172), CGPoint(x: 688, y: 182)] {
        context.fill(Path(ellipseIn: CGRect(x: point.x - 14, y: point.y - 14, width: 28, height: 28)), with: .color(Brand.amber))
      }

    case .graduationCap:
      let cap = Path { path in
        path.move(to: CGPoint(x: 330, y: 288))
        path.addLine(to: CGPoint(x: 346, y: 226))
        path.addLine(to: CGPoint(x: 678, y: 226))
        path.addLine(to: CGPoint(x: 694, y: 288))
        Self.addSeat(to: &path, left: 330, right: 694, lift: 10, reversed: true)
        path.closeSubpath()
      }
      context.fill(cap, with: .color(ink))
      let board = Path { path in
        path.move(to: CGPoint(x: 300, y: 214))
        path.addLine(to: CGPoint(x: 512, y: 160))
        path.addLine(to: CGPoint(x: 724, y: 214))
        path.addLine(to: CGPoint(x: 512, y: 268))
        path.closeSubpath()
      }
      context.fill(board, with: .color(ink))
      context.stroke(board, with: .color(Color(white: 0.3)), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
      context.stroke(Path { path in
        path.move(to: CGPoint(x: 512, y: 214))
        path.addLine(to: CGPoint(x: 674, y: 238))
        path.addLine(to: CGPoint(x: 680, y: 330))
      }, with: .color(Brand.amber), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
      context.fill(Path(ellipseIn: CGRect(x: 500, y: 202, width: 24, height: 24)), with: .color(Brand.amber))
      context.fill(Path(roundedRect: CGRect(x: 668, y: 322, width: 24, height: 44), cornerRadius: 6), with: .color(Brand.amber))

    case .captainCap:
      // A white captain's cap with a navy band, a black visor, and a gold badge: the plan for the whole voyage.
      // The visor first, so the cap's band sits over its top edge.
      let visor = Path { path in
        path.move(to: CGPoint(x: 400, y: 330))
        path.addQuadCurve(to: CGPoint(x: 624, y: 330), control: CGPoint(x: 512, y: 430))
        path.addQuadCurve(to: CGPoint(x: 400, y: 330), control: CGPoint(x: 512, y: 340))
        path.closeSubpath()
      }
      context.fill(visor, with: .color(Color(white: 0.12)))
      let crownShape = Path { path in
        path.move(to: CGPoint(x: 324, y: 290))
        path.addCurve(to: CGPoint(x: 512, y: 168), control1: CGPoint(x: 280, y: 196), control2: CGPoint(x: 410, y: 168))
        path.addCurve(to: CGPoint(x: 700, y: 290), control1: CGPoint(x: 614, y: 168), control2: CGPoint(x: 744, y: 196))
        Self.addSeat(to: &path, left: 324, right: 700, lift: 0, reversed: true)
        path.closeSubpath()
      }
      context.fill(crownShape, with: .color(.white))
      context.stroke(crownShape, with: .color(Brand.owlWing), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
      var banded = context
      banded.clip(to: crownShape)
      Self.band(in: &banded, left: 300, right: 724, lift: 22, width: 46, color: ink)
      context.fill(Path(ellipseIn: CGRect(x: 488, y: 214, width: 48, height: 48)), with: .color(Brand.amber))
      context.fill(Path(ellipseIn: CGRect(x: 501, y: 227, width: 22, height: 22)), with: .color(Color(red: 0.85, green: 0.55, blue: 0.05)))

    case .hardHat:
      // A builder's hard hat: the toolkit is put to work.
      let dome = Path { path in
        path.move(to: CGPoint(x: 334, y: 280))
        path.addCurve(to: CGPoint(x: 512, y: 140), control1: CGPoint(x: 334, y: 188), control2: CGPoint(x: 420, y: 140))
        path.addCurve(to: CGPoint(x: 690, y: 280), control1: CGPoint(x: 604, y: 140), control2: CGPoint(x: 690, y: 188))
        Self.addSeat(to: &path, left: 334, right: 690, lift: 18, reversed: true)
        path.closeSubpath()
      }
      context.fill(dome, with: .color(Brand.amber))
      var ridge = context
      ridge.clip(to: dome)
      ridge.fill(Path(roundedRect: CGRect(x: 492, y: 142, width: 40, height: 240), cornerRadius: 16), with: .color(Color(red: 1, green: 0.8, blue: 0.35)))
      Self.band(in: &context, left: 308, right: 716, lift: 12, width: 38, color: Color(red: 0.88, green: 0.56, blue: 0.06))

    case .pocketWatch:
      // A gold pocket watch on a chain across his chest: patience, measured.
      let chain = Path { path in
        path.move(to: CGPoint(x: 410, y: 612))
        path.addQuadCurve(to: CGPoint(x: 560, y: 640), control: CGPoint(x: 480, y: 668))
      }
      context.stroke(chain, with: .color(Brand.amber), style: StrokeStyle(lineWidth: 7, lineCap: .round, dash: [2, 12]))
      context.fill(Path(ellipseIn: CGRect(x: 552, y: 600, width: 20, height: 20)), with: .color(Brand.amber))
      context.fill(Path(ellipseIn: CGRect(x: 520, y: 620, width: 104, height: 104)), with: .color(Brand.amber))
      context.fill(Path(ellipseIn: CGRect(x: 532, y: 632, width: 80, height: 80)), with: .color(.white))
      context.stroke(Path { path in
        path.move(to: CGPoint(x: 572, y: 672)); path.addLine(to: CGPoint(x: 572, y: 646))
        path.move(to: CGPoint(x: 572, y: 672)); path.addLine(to: CGPoint(x: 592, y: 682))
      }, with: .color(ink), style: StrokeStyle(lineWidth: 6, lineCap: .round))

    case .flockCap:
      // The flock's knit scarf, mint with white stripes, wrapped once with one end hanging down.
      let mint = Brand.buy
      let deep = Color(red: 0.04, green: 0.5, blue: 0.32)
      let wrap = Path { path in
        path.move(to: CGPoint(x: 352, y: 548))
        path.addQuadCurve(to: CGPoint(x: 672, y: 548), control: CGPoint(x: 512, y: 612))
        path.addLine(to: CGPoint(x: 668, y: 606))
        path.addQuadCurve(to: CGPoint(x: 356, y: 606), control: CGPoint(x: 512, y: 674))
        path.closeSubpath()
      }
      var clipped = context
      clipped.clip(to: body)
      clipped.fill(wrap, with: .color(mint))
      var stripes = clipped
      stripes.clip(to: wrap)
      for x in stride(from: CGFloat(372), through: 660, by: 48) {
        stripes.fill(Path(CGRect(x: x, y: 520, width: 14, height: 180)), with: .color(.white.opacity(0.85)))
      }
      clipped.stroke(wrap, with: .color(deep), lineWidth: 5)
      let tail = Path { path in
        path.move(to: CGPoint(x: 560, y: 622))
        path.addLine(to: CGPoint(x: 616, y: 614))
        path.addLine(to: CGPoint(x: 632, y: 760))
        path.addLine(to: CGPoint(x: 582, y: 768))
        path.closeSubpath()
      }
      context.fill(tail, with: .color(mint))
      var tailStripes = context
      tailStripes.clip(to: tail)
      for y in stride(from: CGFloat(650), through: 740, by: 40) {
        tailStripes.fill(Path(CGRect(x: 550, y: y, width: 100, height: 14)), with: .color(.white.opacity(0.85)))
      }
      context.stroke(tail, with: .color(deep), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
      for x in stride(from: CGFloat(586), through: 628, by: 14) {
        context.stroke(Path { $0.move(to: CGPoint(x: x, y: 768)); $0.addLine(to: CGPoint(x: x + 1, y: 794)) },
                       with: .color(mint), style: StrokeStyle(lineWidth: 7, lineCap: .round))
      }


    case .beret:
      // A writer's beret, tipped to one side, for the journal keeper.
      let beret = Path { path in
        path.move(to: CGPoint(x: 318, y: 292))
        path.addCurve(to: CGPoint(x: 552, y: 180), control1: CGPoint(x: 300, y: 212), control2: CGPoint(x: 444, y: 180))
        path.addCurve(to: CGPoint(x: 712, y: 292), control1: CGPoint(x: 660, y: 180), control2: CGPoint(x: 744, y: 236))
        Self.addSeat(to: &path, left: 318, right: 712, lift: 6, reversed: true)
        path.closeSubpath()
      }
      context.fill(beret, with: .color(Color(red: 0.58, green: 0.12, blue: 0.2)))
      var shine = context
      shine.clip(to: beret)
      shine.fill(Path(ellipseIn: CGRect(x: 400, y: 200, width: 120, height: 54)), with: .color(.white.opacity(0.14)))
      Self.band(in: &context, left: 322, right: 708, lift: 8, width: 18, color: Color(red: 0.45, green: 0.08, blue: 0.15))
      context.fill(Path(roundedRect: CGRect(x: 540, y: 160, width: 20, height: 30), cornerRadius: 6), with: .color(Color(red: 0.45, green: 0.08, blue: 0.15)))

    case .bankerVisor:
      // A straw gardener's hat with a green band and a sprout on top: dividends, growing. (Stored as bankerVisor.)
      let straw = Color(red: 0.95, green: 0.82, blue: 0.5)
      let weave = Color(red: 0.8, green: 0.64, blue: 0.32)
      let crown = Path { path in
        path.move(to: CGPoint(x: 414, y: 330))
        path.addLine(to: CGPoint(x: 418, y: 272))
        path.addCurve(to: CGPoint(x: 512, y: 194), control1: CGPoint(x: 420, y: 222), control2: CGPoint(x: 456, y: 194))
        path.addCurve(to: CGPoint(x: 606, y: 272), control1: CGPoint(x: 568, y: 194), control2: CGPoint(x: 604, y: 222))
        path.addLine(to: CGPoint(x: 610, y: 330))
        path.addQuadCurve(to: CGPoint(x: 414, y: 330), control: CGPoint(x: 512, y: 372))
        path.closeSubpath()
      }
      context.fill(crown, with: .color(straw))
      context.stroke(crown, with: .color(weave), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
      var banded = context
      banded.clip(to: crown)
      Self.band(in: &banded, left: 380, right: 644, lift: 44, width: 28, color: Color(red: 0.04, green: 0.5, blue: 0.32))
      Self.band(in: &context, left: 286, right: 738, lift: 12, width: 50, color: weave)
      Self.band(in: &context, left: 288, right: 736, lift: 12, width: 40, color: straw)
      context.stroke(Path { $0.move(to: CGPoint(x: 512, y: 196)); $0.addQuadCurve(to: CGPoint(x: 520, y: 132), control: CGPoint(x: 506, y: 162)) },
                     with: .color(Color(red: 0.04, green: 0.5, blue: 0.32)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
      for (tip, control) in [(CGPoint(x: 462, y: 122), CGPoint(x: 476, y: 156)), (CGPoint(x: 578, y: 110), CGPoint(x: 566, y: 148))] {
        let leaf = Path { path in
          path.move(to: CGPoint(x: 518, y: 142))
          path.addQuadCurve(to: tip, control: control)
          path.addQuadCurve(to: CGPoint(x: 518, y: 142), control: CGPoint(x: (tip.x + 518) / 2, y: tip.y - 10))
        }
        context.fill(leaf, with: .color(Brand.buy))
      }

    case .topHat:
      context.fill(Path(roundedRect: CGRect(x: 430, y: 104, width: 164, height: 250), cornerRadius: 12), with: .color(ink))
      context.fill(Path(CGRect(x: 430, y: 262, width: 164, height: 34)), with: .color(Brand.sell))
      context.stroke(Path { $0.move(to: CGPoint(x: 450, y: 126)); $0.addLine(to: CGPoint(x: 450, y: 246)) },
                     with: .color(.white.opacity(0.2)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
      // A brim over both ear tufts that curves with his head, like a hat that's really on.
      Self.band(in: &context, left: 326, right: 698, lift: 6, width: 34, color: ink)

    default:
      flag?.drawCap(in: &context)
    }
  }
}
