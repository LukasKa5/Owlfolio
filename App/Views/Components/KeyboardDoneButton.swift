import SwiftUI

extension View {
  /// A Done button above the keyboard, the way iOS apps close a number pad or a multi-line field, which have no return
  /// key to do it. Add it once per screen: every field on the screen shares the same bar.
  func keyboardDoneButton() -> some View {
    modifier(KeyboardDoneButton())
  }
}

private struct KeyboardDoneButton: ViewModifier {
  func body(content: Content) -> some View {
    #if os(iOS)
    content
      .toolbar {
        ToolbarItemGroup(placement: .keyboard) {
          Spacer()
          Button("Done") {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
          }
          .fontWeight(.semibold)
        }
      }
    #else
    content
    #endif
  }
}
