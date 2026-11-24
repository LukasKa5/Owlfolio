import SwiftUI

/// A Dipwise account with an email and a password, for people who'd rather not use Apple or Google. Built like the
/// rest of Dipwise's sheets: Dippy on top, the app's pill switch, fields on cards, one full-width button.
struct CreateAccountView: View {
  var onDone: () -> Void = {}
  private enum Mode: String, CaseIterable, Identifiable {
    case create, signIn
    var id: Self { self }
    var title: LocalizedStringKey { self == .create ? "Create Account" : "Sign In" }
  }

  private enum Field { case name, email, password }

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @State private var mode = Mode.create
  @State private var name = ""
  @State private var email = ""
  @State private var password = ""
  @State private var showsPassword = false
  @State private var errorMessage: String?
  @State private var isWorking = false
  @FocusState private var focus: Field?

  private var isEmailValid: Bool { email.contains("@") && email.contains(".") }
  private var isPasswordLongEnough: Bool { password.count >= 8 }
  private var canSubmit: Bool { isEmailValid && isPasswordLongEnough && !isWorking }

  var body: some View {
    NavigationStack {
      Group {
    VStack(spacing: 0) {
      ScrollView {
        VStack(spacing: 22) {
          VStack(spacing: 10) {
            LivelyOwl(hopsOnTap: true, mood: .calm)
              .frame(width: 70, height: 80)
              .accessibilityHidden(true)
            Text(mode == .create ? "Create your Owlfolio account" : "Welcome back")
              .font(.title2.bold())
              .multilineTextAlignment(.center)
            Text(mode == .create
                 ? "Your stocks, plans and alerts on every device. No spam, ever."
                 : "Sign in to bring your stocks and plans to this device.")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(.top, 36)

          modePicker

          VStack(spacing: 12) {
            if mode == .create {
              field(icon: "person.fill", placeholder: "Name (optional)", text: $name, kind: .name)
            }
            field(icon: "envelope.fill", placeholder: "Email", text: $email, kind: .email)
            passwordField
            if mode == .create {
              Label("At least 8 characters",
                    systemImage: isPasswordLongEnough ? "checkmark.circle.fill" : "circle")
                .font(.footnote.weight(.medium))
                .foregroundStyle(isPasswordLongEnough ? AnyShapeStyle(accent) : AnyShapeStyle(Palette.secondaryText))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .accessibilityLabel(isPasswordLongEnough ? "Password is long enough" : "Password needs at least 8 characters")
                .animation(.snappy, value: isPasswordLongEnough)
            }
          }

          if let errorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
              .font(.subheadline.weight(.medium))
              .foregroundStyle(Palette.loss)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(14)
              .background(Palette.loss.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
              .transition(.opacity)
          }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 20)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
      }
      .scrollDismissesKeyboard(.interactively)

      Button(action: submit) {
        Group {
          if isWorking { ProgressView().tint(Brand.owlInk) } else { Text(mode.title).font(.headline) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(accent)
      .foregroundStyle(Brand.owlInk)
      .disabled(!canSubmit)
      .padding(.horizontal, 22)
      .padding(.bottom, 16)
      .frame(maxWidth: 520)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(HelpSheet.background(isNavy: isNavy).ignoresSafeArea())
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
    }
      }
      .dipwiseSheetBars()
    }
    .tint(isNavy ? Brand.mint : Palette.buy)
    .dipwiseMacSheet(width: 480, height: 640)
    .onChange(of: mode) {
      withAnimation(.smooth) { errorMessage = nil }
    }
    .onAppear { focus = mode == .create ? .name : .email }
  }

  /// Navy in dark mode, like every Dipwise sheet; the app's light sheet otherwise.
  private var isNavy: Bool { colorScheme == .dark }
  private var fieldFill: AnyShapeStyle { isNavy ? AnyShapeStyle(Brand.nightTop) : AnyShapeStyle(Color.white) }
  private var accent: Color { isNavy ? Brand.mint : Palette.buy }

  /// The app's pill switch, the same as the chart ranges.
  private var modePicker: some View {
    HStack(spacing: 4) {
      ForEach(Mode.allCases) { item in
        Button {
          withAnimation(.snappy) { mode = item }
        } label: {
          Text(item.title)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(mode == item ? fieldFill : AnyShapeStyle(.clear), in: .capsule)
            .shadow(color: .black.opacity(mode == item ? 0.08 : 0), radius: 4, y: 1)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(mode == item ? .isSelected : [])
      }
    }
    .padding(4)
    .background(.quaternary.opacity(0.6), in: .capsule)
  }

  private func field(icon: String, placeholder: LocalizedStringKey, text: Binding<String>, kind: Field) -> some View {
    HStack(spacing: 12) {
      Image(systemName: icon)
        .foregroundStyle(Palette.secondaryText)
        .frame(width: 22)
        .accessibilityHidden(true)
      TextField(placeholder, text: text)
        .focused($focus, equals: kind)
        .textContentType(kind == .email ? .username : .name)
        #if os(iOS)
        .keyboardType(kind == .email ? .emailAddress : .default)
        .textInputAutocapitalization(kind == .email ? .never : .words)
        #endif
        .autocorrectionDisabled(kind == .email)
        .submitLabel(.next)
        .onSubmit { focus = kind == .name ? .email : .password }
    }
    .padding(.horizontal, 16)
    .frame(minHeight: 54)
    .background(fieldFill, in: .rect(cornerRadius: 16, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .strokeBorder(focus == kind ? AnyShapeStyle(accent) : AnyShapeStyle(.quaternary), lineWidth: focus == kind ? 2 : 1)
    }
    .animation(.snappy, value: focus)
  }

  private var passwordField: some View {
    HStack(spacing: 12) {
      Image(systemName: "lock.fill")
        .foregroundStyle(Palette.secondaryText)
        .frame(width: 22)
        .accessibilityHidden(true)
      Group {
        if showsPassword {
          TextField("Password", text: $password)
        } else {
          SecureField("Password", text: $password)
        }
      }
      .focused($focus, equals: .password)
      .textContentType(mode == .create ? .newPassword : .password)
      #if os(iOS)
      .textInputAutocapitalization(.never)
      #endif
      .autocorrectionDisabled()
      .submitLabel(.go)
      .onSubmit { if canSubmit { submit() } }
      Button {
        showsPassword.toggle()
      } label: {
        Image(systemName: showsPassword ? "eye.slash" : "eye")
          .foregroundStyle(Palette.secondaryText)
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(showsPassword ? "Hide password" : "Show password")
    }
    .padding(.leading, 16)
    .padding(.trailing, 4)
    .frame(minHeight: 54)
    .background(fieldFill, in: .rect(cornerRadius: 16, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .strokeBorder(focus == .password ? AnyShapeStyle(accent) : AnyShapeStyle(.quaternary), lineWidth: focus == .password ? 2 : 1)
    }
    .animation(.snappy, value: focus)
  }

  private func submit() {
    isWorking = true
    withAnimation(.smooth) { errorMessage = nil }
    Task {
      defer { isWorking = false }
      do {
        let account = try await DipwiseAccounts.send(mode == .create ? .signUp : .logIn, email: email, password: password,
                                                     name: name.isEmpty ? nil : name)
        AccountStore.shared.signIn(account)
        dismiss()
        onDone()
      } catch {
        withAnimation(.smooth) { errorMessage = error.localizedDescription }
      }
    }
  }
}
