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
    case .captainCap: CGRect(x: 380, y: 196, width: 264, height: 1)
    case .hardHat: CGRect(x: 350, y: 166, width: 324, height: 1)
    case .beanie: CGRect(x: 340, y: 114, width: 344, height: 1)
    case .headphones: CGRect(x: 318, y: 150, width: 388, height: 1)
    case .partyHat: CGRect(x: 446, y: 110, width: 146, height: 1)

    case .beret: CGRect(x: 368, y: 188, width: 316, height: 1)
    case .crown: CGRect(x: 420, y: 212, width: 184, height: 1)
    case .graduationCap: CGRect(x: 352, y: 180, width: 320, height: 1)
    case .topHat: CGRect(x: 398, y: 138, width: 228, height: 1)
    case .bankerVisor: CGRect(x: 300, y: 118, width: 424, height: 1)
    default: flag == nil ? nil : CGRect(x: 366, y: 160, width: 292, height: 1)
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
        path.move(to: CGPoint(x: 340, y: 284))
        path.addCurve(to: CGPoint(x: 512, y: 150), control1: CGPoint(x: 350, y: 190), control2: CGPoint(x: 430, y: 150))
        path.addCurve(to: CGPoint(x: 684, y: 284), control1: CGPoint(x: 594, y: 150), control2: CGPoint(x: 674, y: 190))
        path.addCurve(to: CGPoint(x: 512, y: 340), control1: CGPoint(x: 628, y: 312), control2: CGPoint(x: 572, y: 340))
        path.addCurve(to: CGPoint(x: 340, y: 284), control1: CGPoint(x: 452, y: 340), control2: CGPoint(x: 396, y: 312))
        path.closeSubpath()
      }
      context.fill(dome, with: .color(Brand.buy))
      let band = Path { path in
        path.move(to: CGPoint(x: 340, y: 290))
        path.addCurve(to: CGPoint(x: 512, y: 346), control1: CGPoint(x: 396, y: 318), control2: CGPoint(x: 452, y: 346))
        path.addCurve(to: CGPoint(x: 684, y: 290), control1: CGPoint(x: 572, y: 346), control2: CGPoint(x: 628, y: 318))
      }
      context.stroke(band, with: .color(Color(red: 0.04, green: 0.5, blue: 0.32)), style: StrokeStyle(lineWidth: 40, lineCap: .round))
      context.fill(Path(ellipseIn: CGRect(x: 482, y: 116, width: 60, height: 60)), with: .color(.white))

    case .headphones:
      // An explorer's hat, khaki with a dark band: for the one who spread out across markets.
      let khaki = Color(red: 0.84, green: 0.74, blue: 0.52)
      let shade = Color(red: 0.68, green: 0.57, blue: 0.36)
      let crown = Path { path in
        path.move(to: CGPoint(x: 404, y: 312))
        path.addCurve(to: CGPoint(x: 512, y: 176), control1: CGPoint(x: 404, y: 222), control2: CGPoint(x: 450, y: 176))
        path.addCurve(to: CGPoint(x: 620, y: 312), control1: CGPoint(x: 574, y: 176), control2: CGPoint(x: 620, y: 222))
        path.closeSubpath()
      }
      context.fill(crown, with: .color(khaki))
      context.stroke(Path { $0.move(to: CGPoint(x: 512, y: 184)); $0.addQuadCurve(to: CGPoint(x: 500, y: 300), control: CGPoint(x: 492, y: 240)) },
                     with: .color(shade), style: StrokeStyle(lineWidth: 6, lineCap: .round))
      context.fill(Path(roundedRect: CGRect(x: 404, y: 276, width: 216, height: 34), cornerRadius: 6), with: .color(Color(red: 0.36, green: 0.27, blue: 0.16)))
      let brim = Path { path in
        path.move(to: CGPoint(x: 322, y: 330))
        path.addQuadCurve(to: CGPoint(x: 702, y: 330), control: CGPoint(x: 512, y: 280))
        path.addQuadCurve(to: CGPoint(x: 322, y: 330), control: CGPoint(x: 512, y: 372))
        path.closeSubpath()
      }
      context.fill(brim, with: .color(khaki))
      context.stroke(brim, with: .color(shade), style: StrokeStyle(lineWidth: 6, lineJoin: .round))


    case .partyHat:
      let cone = Path { path in
        path.move(to: CGPoint(x: 446, y: 346))
        path.addLine(to: CGPoint(x: 540, y: 140))
        path.addLine(to: CGPoint(x: 592, y: 342))
        path.closeSubpath()
      }
      context.fill(cone, with: .color(Brand.amber))
      var stripes = context
      stripes.clip(to: cone)
      for offset in stride(from: CGFloat(-200), through: 260, by: 52) {
        stripes.stroke(Path { $0.move(to: CGPoint(x: 400 + offset, y: 360)); $0.addLine(to: CGPoint(x: 520 + offset, y: 120)) },
                       with: .color(Brand.sell), lineWidth: 16)
      }
      context.fill(Path(ellipseIn: CGRect(x: 516, y: 112, width: 50, height: 50)), with: .color(Brand.buy))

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
        path.move(to: CGPoint(x: 432, y: 236))
        path.addLine(to: CGPoint(x: 592, y: 236))
        path.addLine(to: CGPoint(x: 600, y: 340))
        path.addQuadCurve(to: CGPoint(x: 424, y: 340), control: CGPoint(x: 512, y: 372))
        path.closeSubpath()
      }
      context.fill(cap, with: .color(ink))
      let board = Path { path in
        path.move(to: CGPoint(x: 352, y: 226))
        path.addLine(to: CGPoint(x: 512, y: 182))
        path.addLine(to: CGPoint(x: 672, y: 226))
        path.addLine(to: CGPoint(x: 512, y: 270))
        path.closeSubpath()
      }
      context.fill(board, with: .color(ink))
      context.stroke(board, with: .color(Color(white: 0.3)), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
      context.stroke(Path { path in
        path.move(to: CGPoint(x: 512, y: 226))
        path.addLine(to: CGPoint(x: 640, y: 246))
        path.addLine(to: CGPoint(x: 646, y: 330))
      }, with: .color(Brand.amber), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
      context.fill(Path(roundedRect: CGRect(x: 634, y: 322, width: 24, height: 40), cornerRadius: 6), with: .color(Brand.amber))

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
        path.move(to: CGPoint(x: 384, y: 330))
        path.addCurve(to: CGPoint(x: 512, y: 168), control1: CGPoint(x: 384, y: 232), control2: CGPoint(x: 440, y: 168))
        path.addCurve(to: CGPoint(x: 640, y: 330), control1: CGPoint(x: 584, y: 168), control2: CGPoint(x: 640, y: 232))
        path.closeSubpath()
      }
      context.fill(dome, with: .color(Brand.amber))
      context.fill(Path(roundedRect: CGRect(x: 494, y: 172, width: 36, height: 158), cornerRadius: 14), with: .color(Color(red: 1, green: 0.8, blue: 0.35)))
      context.fill(Path(roundedRect: CGRect(x: 350, y: 314, width: 324, height: 36), cornerRadius: 18), with: .color(Color(red: 0.88, green: 0.56, blue: 0.06)))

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
        path.move(to: CGPoint(x: 372, y: 318))
        path.addCurve(to: CGPoint(x: 540, y: 206), control1: CGPoint(x: 368, y: 246), control2: CGPoint(x: 446, y: 206))
        path.addCurve(to: CGPoint(x: 672, y: 300), control1: CGPoint(x: 624, y: 206), control2: CGPoint(x: 684, y: 250))
        path.addCurve(to: CGPoint(x: 372, y: 318), control1: CGPoint(x: 600, y: 336), control2: CGPoint(x: 440, y: 342))
        path.closeSubpath()
      }
      context.fill(beret, with: .color(Color(red: 0.58, green: 0.12, blue: 0.2)))
      context.fill(Path(roundedRect: CGRect(x: 528, y: 190, width: 18, height: 26), cornerRadius: 6), with: .color(Color(red: 0.45, green: 0.08, blue: 0.15)))

    case .bankerVisor:
      // A straw gardener's hat with a green band and a sprout on top: dividends, growing. (Stored as bankerVisor.)
      let straw = Color(red: 0.95, green: 0.82, blue: 0.5)
      let weave = Color(red: 0.8, green: 0.64, blue: 0.32)
      let brim = Path { path in
        path.move(to: CGPoint(x: 302, y: 330))
        path.addQuadCurve(to: CGPoint(x: 722, y: 330), control: CGPoint(x: 512, y: 268))
        path.addQuadCurve(to: CGPoint(x: 302, y: 330), control: CGPoint(x: 512, y: 386))
        path.closeSubpath()
      }
      context.fill(brim, with: .color(straw))
      context.stroke(brim, with: .color(weave), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
      let crown = Path { path in
        path.move(to: CGPoint(x: 420, y: 318))
        path.addCurve(to: CGPoint(x: 512, y: 214), control1: CGPoint(x: 420, y: 246), control2: CGPoint(x: 456, y: 214))
        path.addCurve(to: CGPoint(x: 604, y: 318), control1: CGPoint(x: 568, y: 214), control2: CGPoint(x: 604, y: 246))
        path.closeSubpath()
      }
      context.fill(crown, with: .color(straw))
      context.stroke(crown, with: .color(weave), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
      context.fill(Path(roundedRect: CGRect(x: 420, y: 282, width: 184, height: 30), cornerRadius: 6), with: .color(Color(red: 0.04, green: 0.5, blue: 0.32)))
      context.stroke(Path { $0.move(to: CGPoint(x: 512, y: 216)); $0.addQuadCurve(to: CGPoint(x: 520, y: 150), control: CGPoint(x: 506, y: 180)) },
                     with: .color(Color(red: 0.04, green: 0.5, blue: 0.32)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
      for (tip, control) in [(CGPoint(x: 462, y: 140), CGPoint(x: 476, y: 174)), (CGPoint(x: 578, y: 128), CGPoint(x: 566, y: 166))] {
        let leaf = Path { path in
          path.move(to: CGPoint(x: 518, y: 160))
          path.addQuadCurve(to: tip, control: control)
          path.addQuadCurve(to: CGPoint(x: 518, y: 160), control: CGPoint(x: (tip.x + 518) / 2, y: tip.y - 10))
        }
        context.fill(leaf, with: .color(Brand.buy))
      }


    case .topHat:
      context.fill(Path(ellipseIn: CGRect(x: 398, y: 302, width: 228, height: 54)), with: .color(ink))
      context.fill(Path(roundedRect: CGRect(x: 446, y: 140, width: 132, height: 190), cornerRadius: 10), with: .color(ink))
      context.fill(Path(CGRect(x: 446, y: 282, width: 132, height: 28)), with: .color(Brand.sell))
      context.stroke(Path { $0.move(to: CGPoint(x: 462, y: 160)); $0.addLine(to: CGPoint(x: 462, y: 270)) },
                     with: .color(.white.opacity(0.2)), style: StrokeStyle(lineWidth: 10, lineCap: .round))

    default:
      flag?.drawCap(in: &context)
    }
  }
}
