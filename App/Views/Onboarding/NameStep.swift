import SwiftUI

/// The intro's second step: Dippy asks what to call the person. Sharing a name is the first small thing people give,
/// and from here on Dippy uses it, in the tour, the Pro offer and Home's greeting, so the relationship starts right
/// away. It's optional: the button skips it.
struct NameStep: View {
  @Bindable var model: OnboardingModel
  var onSubmit: () -> Void
  @Environment(\.introSpace) private var space
  @FocusState private var isTyping: Bool

  /// Dippy fills what's left: smaller as the keyboard takes the room, left out when there's none.
  private var owlHeight: CGFloat { min(190, space.height * 0.3) }

  private var bubble: LocalizedStringKey {
    model.trimmedName.isEmpty ? "I'm all ears. Well, tufts." : "Hoo! Hi, \(model.trimmedName)!"
  }

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 12 : 20) {
      StepTitle(title: "What should I\n*call you?*", message: "Just your first name. It stays on your devices.")
        .padding(.top, space.isCompactIntro ? 4 : 24)
      TextField("Your first name", text: $model.name)
        .font(.system(.title2, design: .rounded, weight: .bold))
        .multilineTextAlignment(.center)
        .textContentType(.givenName)
        #if os(iOS)
        .textInputAutocapitalization(.words)
        #endif
        .autocorrectionDisabled()
        // The blue Done key: it puts the keyboard away, and Continue below moves on.
        .submitLabel(.done)
        .focused($isTyping)
        .onSubmit { isTyping = false }
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
        .background(Brand.nightMiddle, in: .capsule)
        .overlay {
          Capsule().strokeBorder(isTyping ? Brand.mint : .white.opacity(0.12), lineWidth: isTyping ? 2 : 1)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: 460)
        .animation(.smooth(duration: 0.25), value: isTyping)
      Spacer(minLength: 0)
      if owlHeight > 70 {
        VStack(spacing: 4) {
          SpeechBubble(text: bubble)
            .animation(.snappy, value: model.trimmedName.isEmpty)
          LivelyOwl(mood: .calm)
            .frame(width: owlHeight * StepOwl.size.width / StepOwl.size.height, height: owlHeight)
            .accessibilityHidden(true)
        }
        .transition(.opacity)
      }
      Spacer(minLength: 0)
    }
    .animation(.smooth, value: owlHeight > 70)
    .onDisappear { model.saveName() }
  }
}
