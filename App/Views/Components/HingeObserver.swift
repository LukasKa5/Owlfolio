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
        guard let hinge = context.hinge else { return action(HingePose()) }
        // Partly open by status, or by angle: a tent leans well short of flat and well past closed.
        let degrees = hinge.angle.degrees
        let isTent = hinge.status == .partiallyOpen || (degrees > 15 && degrees < 165)
        OrientationLock.allowsLandscape = true
        action(HingePose(isFoldable: true, isInDeskPose: isTent))
      }
    } else {
      content
    }
    #else
    content
    #endif
  }
}

#if os(iOS)
/// iPhone stays upright everywhere. The one exception is iPhone Duo, whose Desk Mode turns the outer display sideways
/// when it stands like a tent; iPad turns freely.
enum OrientationLock {
  @MainActor static var allowsLandscape = false {
    didSet {
      guard allowsLandscape != oldValue else { return }
      for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
        scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
      }
    }
  }

  @MainActor static var supported: UIInterfaceOrientationMask {
    if UIDevice.current.userInterfaceIdiom == .pad { return .all }
    return allowsLandscape ? .allButUpsideDown : .portrait
  }
}
#endif
