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
  /// Pro's winter outfit, last of the outfits: wearing it lets it snow across the app.
  case christmasHat
  // Shown in `flags` order, not this one; new countries go at the end so saved choices keep their names.
  case flagUS, flagDE, flagAT, flagCH, flagCA, flagBR, flagGB, flagFR, flagIT, flagES, flagNL, flagPL, flagCZ, flagSK, flagJP, flagKR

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
    case .flockCap: String(localized: "Flock Headset")
    case .beret: String(localized: "Writer's Beret")
    case .bankerVisor: String(localized: "Gardener's Hat")
    case .crown: String(localized: "Crown")
    case .graduationCap: String(localized: "Graduation Cap")
    case .topHat: String(localized: "Top Hat")
    case .christmasHat: String(localized: "Christmas Hat")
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
    case .christmasHat: "winter"
    default: nil
    }
  }

  var requiresPro: Bool { self == .topHat || self == .christmasHat || flag != nil }

  /// How far the outfit reaches beyond Dippy himself, in the icon's coordinates, or nil when it stays on him.
  var extent: CGRect? {
    switch self {
    case .captainCap: CGRect(x: 380, y: 196, width: 264, height: 1)
    case .hardHat: CGRect(x: 288, y: 138, width: 448, height: 1)
    case .beanie: CGRect(x: 294, y: 94, width: 436, height: 1)
    case .headphones: CGRect(x: 276, y: 156, width: 472, height: 1)
    case .partyHat: CGRect(x: 316, y: 40, width: 392, height: 1)
    case .flockCap: CGRect(x: 266, y: 222, width: 492, height: 1)
    case .beret: CGRect(x: 300, y: 158, width: 434, height: 1)
    case .crown: CGRect(x: 420, y: 212, width: 184, height: 1)
    case .graduationCap: CGRect(x: 296, y: 156, width: 432, height: 1)
    case .topHat: CGRect(x: 306, y: 102, width: 412, height: 1)
    case .bankerVisor: CGRect(x: 260, y: 104, width: 504, height: 1)
    case .christmasHat: CGRect(x: 300, y: 112, width: 478, height: 1)
    default: flag == nil ? nil : CGRect(x: 366, y: 160, width: 292, height: 1)
    }
  }

  /// The country caps Pro members can wear, one per country, in alphabetical order of their names in the person's
  /// language, so no country is put ahead of another.
  static var flags: [DippyOutfit] {
    allCases.filter { $0.flag != nil }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
  }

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
      let crown = Path { path in
        path.move(to: CGPoint(x: 428, y: 344))
        path.addLine(to: CGPoint(x: 422, y: 236))
        path.addLine(to: CGPoint(x: 470, y: 290))
        path.addLine(to: CGPoint(x: 512, y: 214))
        path.addLine(to: CGPoint(x: 554, y: 290))
        path.addLine(to: CGPoint(x: 602, y: 236))
        path.addLine(to: CGPoint(x: 596, y: 344))
        path.closeSubpath()
      }
      context.fill(crown, with: .color(Brand.amber))
      context.stroke(crown, with: .color(Color(red: 0.85, green: 0.55, blue: 0.05)), style: StrokeStyle(lineWidth: 8, lineJoin: .round))
      context.fill(Path(ellipseIn: CGRect(x: 498, y: 292, width: 28, height: 28)), with: .color(Brand.sell))
      for x in [CGFloat(454), 570] {
        context.fill(Path(ellipseIn: CGRect(x: x - 11, y: 308, width: 22, height: 22)), with: .color(Brand.buy))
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
      let crownShape = Path { path in
        path.move(to: CGPoint(x: 410, y: 316))
        path.addCurve(to: CGPoint(x: 386, y: 232), control1: CGPoint(x: 394, y: 290), control2: CGPoint(x: 372, y: 252))
        path.addCurve(to: CGPoint(x: 638, y: 232), control1: CGPoint(x: 440, y: 196), control2: CGPoint(x: 584, y: 196))
        path.addCurve(to: CGPoint(x: 614, y: 316), control1: CGPoint(x: 652, y: 252), control2: CGPoint(x: 630, y: 290))
        path.closeSubpath()
      }
      context.fill(crownShape, with: .color(.white))
      context.stroke(crownShape, with: .color(Brand.owlWing), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
      context.fill(Path(roundedRect: CGRect(x: 408, y: 292, width: 208, height: 40), cornerRadius: 8), with: .color(ink))
      let visor = Path { path in
        path.move(to: CGPoint(x: 420, y: 326))
        path.addQuadCurve(to: CGPoint(x: 604, y: 326), control: CGPoint(x: 512, y: 384))
        path.addQuadCurve(to: CGPoint(x: 420, y: 326), control: CGPoint(x: 512, y: 350))
        path.closeSubpath()
      }
      context.fill(visor, with: .color(Color(white: 0.12)))
      context.fill(Path(ellipseIn: CGRect(x: 490, y: 238, width: 44, height: 44)), with: .color(Brand.amber))
      context.fill(Path(ellipseIn: CGRect(x: 502, y: 250, width: 20, height: 20)), with: .color(Color(red: 0.85, green: 0.55, blue: 0.05)))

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
      // The flock's headset, mint ear cups and a microphone: for the one who gives the flock their voice.
      let mint = Brand.buy
      let deep = Color(red: 0.04, green: 0.5, blue: 0.32)
      let band = Path { path in
        path.move(to: CGPoint(x: 312, y: 452))
        path.addCurve(to: CGPoint(x: 512, y: 238), control1: CGPoint(x: 296, y: 300), control2: CGPoint(x: 392, y: 238))
        path.addCurve(to: CGPoint(x: 712, y: 452), control1: CGPoint(x: 632, y: 238), control2: CGPoint(x: 728, y: 300))
      }
      context.stroke(band, with: .color(deep), style: StrokeStyle(lineWidth: 30, lineCap: .round))
      context.stroke(band, with: .color(mint), style: StrokeStyle(lineWidth: 16, lineCap: .round))
      // The microphone on its boom, from the left cup to just beside the beak.
      let boom = Path { path in
        path.move(to: CGPoint(x: 318, y: 520))
        path.addQuadCurve(to: CGPoint(x: 452, y: 600), control: CGPoint(x: 330, y: 600))
      }
      context.stroke(boom, with: .color(Brand.owlInk), style: StrokeStyle(lineWidth: 10, lineCap: .round))
      context.fill(Path(roundedRect: CGRect(x: 446, y: 582, width: 44, height: 34), cornerRadius: 17), with: .color(Brand.owlInk))
      context.fill(Path(roundedRect: CGRect(x: 454, y: 590, width: 18, height: 18), cornerRadius: 9), with: .color(mint))
      for x in [CGFloat(312), 712] {
        let cup = Path(roundedRect: CGRect(x: x - 40, y: 418, width: 80, height: 124), cornerRadius: 36)
        context.fill(cup, with: .color(deep))
        context.fill(Path(roundedRect: CGRect(x: x - 30, y: 430, width: 60, height: 100), cornerRadius: 28), with: .color(mint))
        context.fill(Path(roundedRect: CGRect(x: x - 12, y: 452, width: 24, height: 56), cornerRadius: 12), with: .color(.white.opacity(0.35)))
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

    case .christmasHat:
      // A soft red Christmas hat whose tip flops over to his left, with a white fur brim over both ear tufts and a pom-pom.
      let red = Color(red: 0.86, green: 0.13, blue: 0.17)
      let fold = Color(red: 0.62, green: 0.06, blue: 0.11)
      let hat = Path { path in
        path.move(to: CGPoint(x: 330, y: 292))
        path.addCurve(to: CGPoint(x: 548, y: 122), control1: CGPoint(x: 328, y: 188), control2: CGPoint(x: 424, y: 120))
        path.addCurve(to: CGPoint(x: 738, y: 214), control1: CGPoint(x: 646, y: 122), control2: CGPoint(x: 712, y: 150))
        path.addCurve(to: CGPoint(x: 646, y: 178), control1: CGPoint(x: 706, y: 196), control2: CGPoint(x: 672, y: 176))
        path.addCurve(to: CGPoint(x: 696, y: 292), control1: CGPoint(x: 676, y: 206), control2: CGPoint(x: 694, y: 246))
        Self.addSeat(to: &path, left: 330, right: 696, lift: 8, reversed: true)
        path.closeSubpath()
      }
      context.fill(hat, with: .color(red))
      // The fold where the tip bends over, and a soft highlight on the dome, so it reads as felt, not a flat shape.
      var shaded = context
      shaded.clip(to: hat)
      shaded.stroke(Path { $0.move(to: CGPoint(x: 600, y: 140)); $0.addQuadCurve(to: CGPoint(x: 652, y: 238), control: CGPoint(x: 660, y: 170)) },
                    with: .color(fold.opacity(0.75)), style: StrokeStyle(lineWidth: 16, lineCap: .round))
      shaded.stroke(Path { $0.move(to: CGPoint(x: 392, y: 262)); $0.addQuadCurve(to: CGPoint(x: 500, y: 150), control: CGPoint(x: 404, y: 178)) },
                    with: .color(.white.opacity(0.18)), style: StrokeStyle(lineWidth: 14, lineCap: .round))
      Self.band(in: &context, left: 314, right: 710, lift: 20, width: 58, color: Color(red: 0.86, green: 0.9, blue: 0.95))
      Self.band(in: &context, left: 316, right: 708, lift: 24, width: 48, color: .white)
      context.fill(Path(ellipseIn: CGRect(x: 700, y: 176, width: 78, height: 78)), with: .color(Color(red: 0.86, green: 0.9, blue: 0.95)))
      context.fill(Path(ellipseIn: CGRect(x: 703, y: 177, width: 70, height: 70)), with: .color(.white))

    default:
      flag?.drawCap(in: &context)
    }
  }
}
