import SwiftUI

/// The app's one primary button: a filled capsule in the tint, with text that always reads on it. White on the deep
/// green of light screens, ink on the mint of navy ones.
struct DipwisePrimaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.headline)
      .foregroundStyle(Palette.onTint)
      .padding(.horizontal, 18)
      .padding(.vertical, 10)
      .frame(minHeight: 44)
      .background {
        // A Mac draws the tint grey while its window isn't active, so while a sheet slides in its buttons would flash
        // white or black before taking their color. They always keep their color here.
        Capsule().fill(.tint)
          #if os(macOS)
          .environment(\.controlActiveState, .key)
          .environment(\.appearsActive, true)
          #endif
      }
      .contentShape(.capsule)
      .opacity(isEnabled ? 1 : 0.4)
      .scaleEffect(configuration.isPressed ? 0.97 : 1)
      .animation(.snappy(duration: 0.2), value: configuration.isPressed)
  }
}

extension ButtonStyle where Self == DipwisePrimaryButtonStyle {
  static var dipwisePrimary: DipwisePrimaryButtonStyle { DipwisePrimaryButtonStyle() }
}
