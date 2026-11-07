import SwiftUI

extension View {
  /// Reports whether iPhone Duo stands in its desk pose: partly open, like a tent or a laptop. Desk Mode only makes
  /// sense then, so it's offered only then. Every other device always reports false.
  func onDeskPoseChange(_ action: @escaping (Bool) -> Void) -> some View {
    modifier(HingeObserver(action: action))
  }
}

private struct HingeObserver: ViewModifier {
  var action: (Bool) -> Void

  func body(content: Content) -> some View {
    #if os(iOS)
    if #available(iOS 27.1, *) {
      content.onHingeChange { _, context in action(context.hinge?.status == .partiallyOpen) }
    } else {
      content
    }
    #else
    content
    #endif
  }
}
