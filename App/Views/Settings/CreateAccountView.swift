import SwiftUI

/// A Dipwise account with an email and a password, for people who'd rather not use Apple or Google.
struct CreateAccountView: View {
  var onDone: () -> Void = {}
  private enum Mode: String, CaseIterable, Identifiable {
    case create, signIn
    var id: Self { self }
    var title: LocalizedStringKey { self == .create ? "Create Account" : "Sign In" }
  }

  private enum Field { case name, email, password }

  @Environment(\.dismiss) private var dismiss
  @State private var mode = Mode.create
  @State private var name = ""
  @State private var email = ""
  @State private var password = ""
  @State private var errorMessage: String?
  @State private var isWorking = false
  @FocusState private var focus: Field?

  private var canSubmit: Bool { email.contains("@") && password.count >= 8 && !isWorking }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Picker("Account", selection: $mode) {
            ForEach(Mode.allCases) { Text($0.title).tag($0) }
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets())
        }
        Section {
          if mode == .create {
            TextField("Name (optional)", text: $name)
              .textContentType(.name)
              .focused($focus, equals: .name)
          }
          TextField("Email", text: $email)
            .keyboardType(.emailAddress)
            .textContentType(.username)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focus, equals: .email)
          SecureField("Password", text: $password)
            .textContentType(mode == .create ? .newPassword : .password)
            .focused($focus, equals: .password)
        } footer: {
          if mode == .create { Text("At least 8 characters.") }
        }
        .dipwiseRows()
        if let errorMessage {
          Section {
            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
              .font(.footnote)
              .foregroundStyle(Palette.loss)
          }
          .dipwiseRows()
        }
        Section {
          Button(action: submit) {
            Group {
              if isWorking { ProgressView() } else { Text(mode.title).font(.headline) }
            }
            .frame(maxWidth: .infinity, minHeight: 34)
          }
          .buttonStyle(.dipwisePrimary)
          .disabled(!canSubmit)
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets())
        }
      }
      .dipwiseListStyle()
      .navigationTitle(mode.title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close", systemImage: "xmark") { dismiss() }
        }
      }
      .onChange(of: mode) { errorMessage = nil }
    }
  }

  private func submit() {
    isWorking = true
    errorMessage = nil
    Task {
      defer { isWorking = false }
      do {
        let account = try await DipwiseAccounts.send(mode == .create ? .signUp : .logIn, email: email, password: password,
                                                     name: name.isEmpty ? nil : name)
        AccountStore.shared.signIn(account)
        dismiss()
        onDone()
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }
}
