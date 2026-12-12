import SwiftUI

extension View {
  /// How a number pad or a multi-line field, which have no return key, is put away, the way Notes and Reminders do it:
  /// while the field is being typed in, the navigation bar's trailing corner holds a checkmark that finishes typing.
  /// In a sheet that corner is already its Save button, which turns into the checkmark by itself (see
  /// `dipwiseSheetConfirm`), so the field adds nothing there. Scrolling also slides the keyboard away with the finger.
  func keyboardDoneButton() -> some View {
    modifier(KeyboardDoneButton())
  }
}

extension EnvironmentValues {
  /// Set inside a sheet whose Save button stands in for the keyboard's checkmark while typing.
  @Entry var sheetConfirmHandlesKeyboard = false
}

private struct KeyboardDoneButton: ViewModifier {
  @Environment(\.sheetConfirmHandlesKeyboard) private var sheetConfirmHandlesKeyboard
  @FocusState private var isFocused: Bool

  func body(content: Content) -> some View {
    #if os(iOS)
    content
      .focused($isFocused)
      .scrollDismissesKeyboard(.interactively)
      .toolbar {
        if isFocused && !sheetConfirmHandlesKeyboard {
          ToolbarItem(placement: .primaryAction) {
            Button(role: .confirm) { isFocused = false }
          }
        }
      }
    #else
    content
    #endif
  }
}

#if os(iOS)
/// Whether the on-screen keyboard is up, from the moment it starts sliding in until it starts sliding away, so a
/// button that depends on it changes in step with the keyboard.
struct KeyboardVisibility: ViewModifier {
  @Binding var isVisible: Bool

  func body(content: Content) -> some View {
    content
      .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
        isVisible = true
      }
      .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
        isVisible = false
      }
  }
}

/// A sheet's Save button, which becomes a checkmark that puts the keyboard away while something is being typed, so
/// the person finishes typing first and then saves, in the same corner.
struct SheetConfirmButton: ViewModifier {
  var title: LocalizedStringKey
  var isDisabled: Bool
  var action: () -> Void
  @State private var isTyping = false

  func body(content: Content) -> some View {
    content
      .environment(\.sheetConfirmHandlesKeyboard, true)
      .modifier(KeyboardVisibility(isVisible: $isTyping.animation(.smooth)))
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          if isTyping {
            Button(role: .confirm) {
              UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
          } else {
            Button(title, action: action)
              .disabled(isDisabled)
          }
        }
      }
  }
}
#endif
