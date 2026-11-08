import AuthenticationServices
import SwiftUI

/// The intro's last slide: sign in with Apple or Google if you'd like to. Everything works without an account, and the
/// button below the slide says so.
struct AccountStep: View {
  var onSignedIn: () -> Void
  @State private var showsEmail = false

  var body: some View {
    VStack(spacing: 24) {
      LivelyOwl(mood: .calm, greeting: .wave, greetingDelay: 0.4)
        .frame(width: StepOwl.size.width, height: StepOwl.size.height)
      StepTitle(title: "One last thing", message: "Sign in to have your stocks and alerts on every device. Or skip it, and everything stays on this device.")
      VStack(spacing: 4) {
        SignInButtons(isOnDark: true, onSignedIn: onSignedIn)
        Button {
          showsEmail = true
        } label: {
          Text("Use Email Instead")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Brand.mint)
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
      }
      .frame(maxWidth: 380)
      .padding(.horizontal, 28)
    }
    .dipwiseSheet(isPresented: $showsEmail) { CreateAccountView(onDone: onSignedIn) }
  }
}

/// Sign in with Apple and with Google, for the intro and the profile.
struct SignInButtons: View {
  var isOnDark: Bool
  var onSignedIn: () -> Void = {}
  @State private var errorMessage: String?

  /// App Store builds hide Google until it's set up; development builds show it, so the screen can be checked.
  private var showsGoogle: Bool {
    #if DEBUG
    true
    #else
    GoogleAuth.isConfigured
    #endif
  }

  var body: some View {
    VStack(spacing: 12) {
      #if os(macOS)
      // Apple's own button draws small and boxy on the Mac, so both buttons are drawn alike here.
      Button(action: signInWithApple) {
        providerLabel("Sign in with Apple") {
          Image(systemName: "apple.logo")
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(.black)
        }
      }
      .buttonStyle(.plain)
      #else
      SignInWithAppleButton(.signIn) { request in
        request.requestedScopes = [.fullName, .email]
      } onCompletion: { result in
        switch result {
        case .success(let authorization):
          if let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
            AccountStore.shared.signIn(with: credential)
            onSignedIn()
          }
        case .failure(let error):
          show(error)
        }
      }
      .signInWithAppleButtonStyle(isOnDark ? .white : .black)
      .frame(height: 52)
      .clipShape(.capsule)
      #endif
      if showsGoogle {
        Button(action: signInWithGoogle) {
          providerLabel("Sign in with Google") {
            GoogleMark().frame(width: 20, height: 20)
          }
        }
        .buttonStyle(.plain)
      }
      if let errorMessage {
        Text(errorMessage)
          .font(.footnote)
          .foregroundStyle(Palette.loss)
          .multilineTextAlignment(.center)
      }
    }
  }

  private func providerLabel<Mark: View>(_ title: LocalizedStringKey, @ViewBuilder mark: () -> Mark) -> some View {
    HStack(spacing: 10) {
      mark()
      Text(title)
        .font(.system(size: 19, weight: .medium))
        .foregroundStyle(.black)
    }
    .frame(maxWidth: .infinity, minHeight: 52)
    .background(.white, in: .capsule)
    .overlay { Capsule().strokeBorder(.black.opacity(isOnDark ? 0 : 0.15)) }
    .contentShape(.capsule)
  }

  #if os(macOS)
  private func signInWithApple() {
    let request = ASAuthorizationAppleIDProvider().createRequest()
    request.requestedScopes = [.fullName, .email]
    let controller = ASAuthorizationController(authorizationRequests: [request])
    let delegate = AppleSignInDelegate { result in
      switch result {
      case .success(let credential):
        AccountStore.shared.signIn(with: credential)
        onSignedIn()
      case .failure(let error):
        show(error)
      }
    }
    AppleSignInDelegate.current = delegate
    controller.delegate = delegate
    controller.presentationContextProvider = delegate
    controller.performRequests()
  }
  #endif

  private func signInWithGoogle() {
    #if os(iOS)
    guard let anchor = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.keyWindow else { return }
    #else
    guard let anchor = NSApp.keyWindow else { return }
    #endif
    Task {
      do {
        AccountStore.shared.signIn(try await GoogleAuth.signIn(anchor: anchor))
        onSignedIn()
      } catch {
        show(error)
      }
    }
  }

  private func show(_ error: Error) {
    // Closing the sign-in sheet isn't a problem worth a message.
    if (error as? ASAuthorizationError)?.code == .canceled || (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return }
    errorMessage = error.localizedDescription
  }
}

/// Google's four-color "G", drawn in code.
private struct GoogleMark: View {
  var body: some View {
    Canvas { context, size in
      let line = size.width * 0.22
      let radius = (size.width - line) / 2
      let center = CGPoint(x: size.width / 2, y: size.height / 2)
      let red = Color(red: 0.92, green: 0.26, blue: 0.21), yellow = Color(red: 0.98, green: 0.74, blue: 0.02)
      let green = Color(red: 0.2, green: 0.66, blue: 0.33), blue = Color(red: 0.26, green: 0.52, blue: 0.96)
      for (start, end, color) in [(215.0, 325.0, red), (145.0, 215.0, yellow), (40.0, 145.0, green), (0.0, 40.0, blue)] {
        let arc = Path { $0.addArc(center: center, radius: radius, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false) }
        context.stroke(arc, with: .color(color), lineWidth: line)
      }
      context.fill(Path(CGRect(x: center.x, y: center.y - line / 2, width: size.width / 2, height: line)), with: .color(Color(red: 0.26, green: 0.52, blue: 0.96)))
    }
    .accessibilityHidden(true)
  }
}

#if os(macOS)
/// Carries one Sign in with Apple request made from the Mac's own button.
private final class AppleSignInDelegate: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
  @MainActor static var current: AppleSignInDelegate?
  private let completion: (Result<ASAuthorizationAppleIDCredential, Error>) -> Void

  init(completion: @escaping (Result<ASAuthorizationAppleIDCredential, Error>) -> Void) {
    self.completion = completion
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
    if let credential = authorization.credential as? ASAuthorizationAppleIDCredential { completion(.success(credential)) }
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
    completion(.failure(error))
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    NSApp.keyWindow ?? ASPresentationAnchor()
  }
}
#endif

/// After the intro, for people who didn't buy Pro: one calm offer to sign in, so their stocks can follow them to
/// other devices, and an equally clear way to carry on without an account.
struct OnboardingAccountSheet: View {
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 12)
      AccountStep { dismiss() }
      Spacer(minLength: 12)
      Button {
        dismiss()
      } label: {
        Text("Continue Without Account")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 6)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(Palette.buy)
      .foregroundStyle(Brand.owlInk)
      .padding(.horizontal, 22)
      .padding(.bottom, 16)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Brand.nightMiddle.ignoresSafeArea())
    .environment(\.colorScheme, .dark)
    .dipwiseMacSheet(width: 480, height: 620)
    .interactiveDismissDisabled(false)
  }
}
