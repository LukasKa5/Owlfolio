import SwiftUI

/// What iPhone Duo's hinge is doing, as far as Dipwise cares.
struct HingePose: Equatable {
  /// The device folds: only iPhone Duo.
  var isFoldable = false
  /// Partly open, standing like a tent or a little laptop: the pose Desk Mode is made for.
  var isInDeskPose = false
}

extension View {
  /// Reports iPhone Duo's hinge pose as it changes. Every other device reports a pose that doesn't fold.
  func onHingePoseChange(_ action: @escaping (HingePose) -> Void) -> some View {
    modifier(HingeObserver(action: action))
  }
}

private struct HingeObserver: ViewModifier {
  var action: (HingePose) -> Void

  func body(content: Content) -> some View {
    #if os(iOS)
    if #available(iOS 27.1, *) {
      content.onHingeChange { _, context in
        action(HingePose(isFoldable: context.hinge != nil, isInDeskPose: context.hinge?.status == .partiallyOpen))
      }
    } else {
      content
    }
    #else
    content
    #endif
  }
}
