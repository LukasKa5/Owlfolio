#if os(macOS)
import SwiftUI

/// The Mac's type scale. macOS sets text 11 to 13 points and has no Dynamic Type, which made Owlfolio's cards, built
/// for reading at a glance, look tiny in a big window. These are the same text styles a step up, close to the
/// sizes on iPad, and they shadow SwiftUI's on the Mac only, so every `.font(.headline)` in the app picks them up.
/// iPhone and iPad keep the system's styles and Dynamic Type.
extension Font {
  static var largeTitle: Font { .system(size: 30, weight: .bold) }
  static var title: Font { .system(size: 25, weight: .bold) }
  static var title2: Font { .system(size: 21, weight: .bold) }
  static var title3: Font { .system(size: 18, weight: .semibold) }
  static var headline: Font { .system(size: 15, weight: .semibold) }
  static var body: Font { .system(size: 15) }
  static var callout: Font { .system(size: 14) }
  static var subheadline: Font { .system(size: 13.5) }
  static var footnote: Font { .system(size: 12.5) }
  static var caption: Font { .system(size: 12) }
  static var caption2: Font { .system(size: 11) }
}
#endif
