import SwiftData
import SwiftUI

/// The person's own place in the app: who they are, what they've built, and their plan. Signed out, it's the same
/// screen with an invitation to sign in, since everything else works without an account.
struct ProfileView: View {
  @Query private var holdings: [Holding]
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(ProgressStore.self) private var progress
  @Environment(\.dismiss) private var dismiss
  @State private var showsPaywall = false
  @State private var showsManage = false
  @State private var showsProgress = false
  @State private var showsSignOut = false
  @State private var showsDelete = false
  @AppStorage(DippyName.key) private var nickname = ""
  @State private var showsRedeem = false
  @State private var showsCreate = false
  @State private var isRestoring = false
  @State private var restoreMessage: LocalizedStringKey?
  @Environment(\.modelContext) private var modelContext
  @Environment(FlockService.self) private var flock
  @State private var deleteError: String?

  private var account: AccountStore.Account? { AccountStore.shared.account }
  private var activeAlerts: Int { holdings.reduce(0) { $0 + $1.activeAlerts.count } }

  var body: some View {
    ScrollView {
      VStack(spacing: 24) {
        hero
        stats
        planCard
        links
        if account != nil { accountActions }
        Text("Owlfolio works the same without an account.")
          .font(.footnote)
          .foregroundStyle(Palette.secondaryText)
          .multilineTextAlignment(.center)
          .padding(.horizontal, 12)
      }
      .padding(20)
      .frame(maxWidth: 600)
      .frame(maxWidth: .infinity)
      .dipwiseNoSideScroll()
    }
    .background(Palette.canvas)
    .navigationTitle("Profile")
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(isPresented: $showsProgress) { ProgressHubView() }
    .dipwiseManageSubscriptions(isPresented: $showsManage)
    .offerCodeRedemption(isPresented: $showsRedeem)
    .dipwiseSheet(isPresented: $showsCreate) { CreateAccountView() }
    .alert("Couldn't delete your account", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(deleteError ?? "")
    }
    .confirmationDialog("Sign out of Owlfolio?", isPresented: $showsSignOut, titleVisibility: .visible) {
      Button("Sign Out", role: .destructive) { AccountStore.shared.signOut() }
    } message: {
      Text("Your stocks, plans and alerts stay on this device, but stop syncing with your other devices. Sign in again any time to bring everything back.")
    }
    .alert("Delete your account?", isPresented: $showsDelete) {
      Button("Cancel", role: .cancel) {}
      Button("Delete Account", role: .destructive, action: deleteAccount)
    } message: {
      Text("Your account and all your data are deleted from every device: stocks, plans, alerts, progress and what you shared with the Flock. This can't be undone. A subscription continues until you cancel it in Manage Subscription.")
    }
  }

  /// Deleting the account deletes everything, everywhere: stocks, plans and alerts on every device, what was shared
  /// with the Flock, settings and the account itself. A subscription stays with the Apple Account.
  private func deleteAccount() {
    Task {
      await UserData.deleteEverything(in: modelContext, flock: flock)
      DataStore.shared.resetToLocal()
    }
  }

  private func restore() {
    isRestoring = true
    restoreMessage = nil
    Task {
      await subscription.restore()
      isRestoring = false
      restoreMessage = subscription.isPro ? "Your purchases are restored." : "No purchases found for this Apple Account."
    }
  }

  // MARK: Hero

  private var hero: some View {
    VStack(spacing: 14) {
      ProfileAvatar(size: 96)
      if let account {
        VStack(spacing: 4) {
          if let name = DippyName.resolve(nickname) {
            Text(name)
              .font(.title2.bold())
          }
          if let email = account.email {
            Text(email)
              .font(.subheadline)
              .foregroundStyle(.white.opacity(0.8))
          }
        }
        nameField
        HStack(spacing: 8) {
          Label(account.provider == .apple ? "Signed in with Apple" : (account.provider == .google ? "Signed in with Google" : "Owlfolio account"),
                systemImage: account.provider == .apple ? "apple.logo" : "person.crop.circle.badge.checkmark")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.8))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.white.opacity(0.1), in: .capsule)
          if subscription.isPro { ProBadge() }
        }
      } else {
        nameField
        VStack(spacing: 6) {
          Text("Use Owlfolio on all your devices")
            .font(.title2.bold())
            .multilineTextAlignment(.center)
          Text("Sign in to sync your stocks, alerts and progress to every device with your Apple Account. Without an account, everything stays on this device.")
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.8))
            .multilineTextAlignment(.center)
        }
        SignInButtons(isOnDark: true)
          .frame(maxWidth: 360)
        Button {
          showsCreate = true
        } label: {
          Text("Use Email Instead")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Brand.mint)
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
      }
    }
    .frame(maxWidth: .infinity)
    .padding(24)
    .heroCardStyle()
  }

  /// What Dippy calls you, typed right here, with or without an account. Signing in fills it with your first name if
  /// it's still empty.
  private var nameField: some View {
    VStack(spacing: 6) {
      Text("What should Dippy call you?")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.85))
      TextField("Your name", text: $nickname)
        .font(.headline)
        .multilineTextAlignment(.center)
        #if os(iOS)
        .textContentType(.givenName)
        #endif
        .submitLabel(.done)
        .autocorrectionDisabled()
        .foregroundStyle(.white)
        .tint(Brand.mint)
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .background(.white.opacity(0.12), in: .capsule)
        .overlay { Capsule().strokeBorder(.white.opacity(0.18)) }
        .frame(maxWidth: 300)
        .onAppear {
          if nickname.isEmpty, let first = DippyName.firstName(account?.name) { nickname = first }
        }
    }
  }

  // MARK: Stats

  private var stats: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
      stat("\(progress.streak)", "Streak")
      stat("\(progress.longestStreak)", "Best")
      stat("\(holdings.count)", "Stocks")
      stat("\(activeAlerts)", "Alerts")
    }
  }

  private func stat(_ value: String, _ title: LocalizedStringKey) -> some View {
    VStack(spacing: 4) {
      Text(value)
        .font(.title3.bold().monospacedDigit())
        .lineLimit(1)
        .dipwiseScale(0.6)
      Text(title)
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
        .dipwiseScale(0.7)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 14)
    .cardStyle(cornerRadius: 18)
    .accessibilityElement(children: .combine)
  }

  // MARK: Plan

  private var planCard: some View {
    VStack(spacing: 0) {
      Button {
        if subscription.isPro { showsManage = true } else { showsPaywall = true }
      } label: {
        row(subscription.isPro ? "Owlfolio Pro" : "Upgrade to Owlfolio Pro",
            detail: subscription.isPro ? "Manage your subscription" : "Unlimited alerts, your odds, and the full flock",
            systemImage: "crown.fill", tint: Palette.amber)
          .padding(16)
      }
      .buttonStyle(.plain)
      Divider().padding(.leading, 62)
      Button(action: restore) {
        row(isRestoring ? "Restoring…" : "Restore Purchases", detail: restoreMessage, systemImage: "arrow.clockwise", tint: Palette.buy)
          .padding(16)
      }
      .buttonStyle(.plain)
      .disabled(isRestoring)
      Divider().padding(.leading, 62)
      Button {
        showsRedeem = true
      } label: {
        row("Redeem Code", detail: nil, systemImage: "ticket.fill", tint: Palette.buy)
          .padding(16)
      }
      .buttonStyle(.plain)
    }
    .cardStyle()
  }

  // MARK: Links

  private var links: some View {
    VStack(spacing: 0) {
      Button {
        showsProgress = true
      } label: {
        row("Progress and Achievements", detail: progress.streak == 1 ? "1-day streak" : "\(progress.streak)-day streak",
            systemImage: "flame.fill", tint: Palette.amber)
          .padding(16)
      }
      .buttonStyle(.plain)
      Divider().padding(.leading, 62)
      NavigationLink {
        PrivacyPolicyView()
      } label: {
        row("Privacy Policy", detail: nil, systemImage: "hand.raised.fill", tint: Palette.buy)
          .padding(16)
      }
      .buttonStyle(.plain)
    }
    .cardStyle()
  }

  private func row(_ title: LocalizedStringKey, detail: LocalizedStringKey?, systemImage: String, tint: Color) -> some View {
    HStack(spacing: 14) {
      Image(systemName: systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tint)
        .frame(width: 32, height: 32)
        .background(tint.opacity(0.14), in: .rect(cornerRadius: 9, style: .continuous))
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.body.weight(.medium))
          .foregroundStyle(.primary)
        if let detail {
          Text(detail)
            .font(.footnote)
            .foregroundStyle(Palette.secondaryText)
        }
      }
      Spacer(minLength: 8)
      Image(systemName: "chevron.forward")
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
    }
    .contentShape(.rect)
  }

  // MARK: Account

  private var accountActions: some View {
    VStack(spacing: 0) {
      Button("Sign Out") { showsSignOut = true }
        .frame(maxWidth: .infinity, minHeight: 52)
      Divider()
      Button("Delete Account", role: .destructive) { showsDelete = true }
        .frame(maxWidth: .infinity, minHeight: 52)
    }
    .font(.body.weight(.medium))
    .cardStyle()
  }
}

/// Dippy holding up a little sign with the person's name, the way a friend waits at arrivals: both wings come down
/// in front of him and grip the sign's edges. Before there's a name the sign simply says hello.
struct ProfileAvatar: View {
  var size: CGFloat
  @AppStorage(DippyName.key) private var nickname = ""

  /// Where the sign sits, in fractions of `size`.
  private static let sign = CGRect(x: 0.11, y: 0.71, width: 0.78, height: 0.25)

  var body: some View {
    let name = DippyName.resolve(nickname)
    let sign = Self.sign
    ZStack(alignment: .topLeading) {
      // His own folded wings hide: the ones holding the sign are his only pair.
      OwlMark(showsFoldedWings: false)
        .frame(width: size * 0.74, height: size * 0.85)
        .offset(x: size * 0.13)
      // The wings, folded forward from his shoulders, run down behind the sign…
      Canvas { context, _ in
        for side in [CGFloat(-1), 1] { context.drawArm(side: side, size: size) }
      }
      signCard(name ?? String(localized: "Hi!"))
        .frame(width: size * sign.width, height: size * sign.height)
        .offset(x: size * sign.minX, y: size * sign.minY)
      // …and their tips wrap over its edges, in front.
      Canvas { context, _ in
        for side in [CGFloat(-1), 1] { context.drawHand(side: side, size: size, signMidY: sign.midY) }
      }
    }
    .frame(width: size, height: size, alignment: .topLeading)
    .accessibilityHidden(true)
  }

  /// A white card with a mint edge, the name in the app's navy.
  private func signCard(_ text: String) -> some View {
    Text(text)
      .font(.system(size: size * 0.16, weight: .heavy, design: .rounded))
      .foregroundStyle(Brand.owlInk)
      .lineLimit(1)
      .minimumScaleFactor(0.4)
      .padding(.horizontal, size * 0.1)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(.white, in: .rect(cornerRadius: size * 0.06, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
          .strokeBorder(Brand.mint, lineWidth: max(1, size * 0.022))
      }
      .shadow(color: .black.opacity(0.2), radius: size * 0.03, y: size * 0.015)
  }
}

private extension GraphicsContext {
  /// One wing as an arm: from the side of Dippy's body, bowing out a little, down to the sign's edge. `side` is -1
  /// for the wing on the viewer's left and 1 for the right.
  func drawArm(side: CGFloat, size: CGFloat) {
    let x: (CGFloat) -> CGFloat = { size * (0.5 + side * (0.5 - $0)) }
    let y: (CGFloat) -> CGFloat = { size * $0 }
    let arm = Path { path in
      path.move(to: CGPoint(x: x(0.15), y: y(0.38)))
      path.addQuadCurve(to: CGPoint(x: x(0.07), y: y(0.78)), control: CGPoint(x: x(0.03), y: y(0.52)))
      path.addLine(to: CGPoint(x: x(0.2), y: y(0.8)))
      path.addQuadCurve(to: CGPoint(x: x(0.25), y: y(0.48)), control: CGPoint(x: x(0.19), y: y(0.58)))
      path.closeSubpath()
    }
    fill(arm, with: .color(Brand.owlWing))
    stroke(arm, with: .color(Brand.owlFeather), style: StrokeStyle(lineWidth: max(1, size * 0.014), lineJoin: .round))
    // A feather line down the wing, like the folded wings on his body.
    let feather = Path { path in
      path.move(to: CGPoint(x: x(0.14), y: y(0.5)))
      path.addQuadCurve(to: CGPoint(x: x(0.14), y: y(0.7)), control: CGPoint(x: x(0.11), y: y(0.6)))
    }
    stroke(feather, with: .color(Brand.owlFeather.opacity(0.8)), style: StrokeStyle(lineWidth: max(1, size * 0.012), lineCap: .round))
  }

  /// The wing's tip, curled over the front of the sign like a hand, with three feather fingers.
  func drawHand(side: CGFloat, size: CGFloat, signMidY: CGFloat) {
    let x: (CGFloat) -> CGFloat = { size * (0.5 + side * (0.5 - $0)) }
    let center = CGPoint(x: x(0.135), y: size * (signMidY - 0.01))
    let hand = Path(ellipseIn: CGRect(x: center.x - size * 0.06, y: center.y - size * 0.07, width: size * 0.12, height: size * 0.14))
    fill(hand, with: .color(Brand.owlWing))
    stroke(hand, with: .color(Brand.owlFeather), style: StrokeStyle(lineWidth: max(1, size * 0.014)))
    let fingers = Path { path in
      for dy in [CGFloat(-0.025), 0.01, 0.045] {
        path.move(to: CGPoint(x: center.x - side * size * 0.005, y: center.y + size * dy))
        path.addLine(to: CGPoint(x: center.x - side * size * 0.045, y: center.y + size * dy))
      }
    }
    stroke(fingers, with: .color(Brand.owlFeather.opacity(0.85)), style: StrokeStyle(lineWidth: max(1, size * 0.011), lineCap: .round))
  }
}
