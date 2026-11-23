import SwiftUI

extension View {
  /// Keeps a sideways drag on this view for the view itself, the way Stocks' chart works: on iOS 26 a swipe to the
  /// right anywhere on a pushed screen starts going back, so scrubbing a chart from left to right would sometimes slide
  /// the whole page away instead. Vertical drags still scroll the page, and the back swipe works everywhere else.
  func keepsHorizontalDrags() -> some View {
    #if os(iOS)
    gesture(ScrubGuard())
    #else
    self
    #endif
  }
}

#if os(iOS)
import UIKit

/// A pan that begins only for sideways drags and runs alongside every other gesture, which the navigation controller's
/// back swipe is told to wait for. When it begins, the back swipe stands down; when it doesn't, nothing changes.
private struct ScrubGuard: UIGestureRecognizerRepresentable {
  final class Coordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
      guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
      let velocity = pan.velocity(in: pan.view)
      return abs(velocity.x) > abs(velocity.y)
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
      true
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
      var responder: UIResponder? = recognizer.view
      while let current = responder {
        if let navigation = current as? UINavigationController {
          navigation.interactiveContentPopGestureRecognizer?.require(toFail: recognizer)
          break
        }
        responder = current.next
      }
      return true
    }
  }

  func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
    let pan = UIPanGestureRecognizer()
    pan.delegate = context.coordinator
    pan.cancelsTouchesInView = false
    pan.delaysTouchesBegan = false
    pan.delaysTouchesEnded = false
    return pan
  }

  func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {}
}
#endif
