import SwiftUI

/// Owlfolio's privacy policy, readable inside the app. The same text is in Marketing/AppStore/PrivacyPolicy.md for hosting.
struct PrivacyPolicyView: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        Text("Owlfolio is built so your money stays your business.")
          .font(.headline)
        Text("Last updated: November 19, 2026")
          .font(.footnote)
          .foregroundStyle(Palette.secondaryText)
        section("Who is responsible", "Owlfolio is made by Lukáš Kaniansky, who is the controller of your data under the GDPR. You can reach us from Settings → Contact Support.")
        section("The short version", "No ads, no trackers, no data sales, and no account needed. Your portfolio lives on your devices and in your own private iCloud. Owlfolio only sends what a feature needs to work, and you can delete all of it at any time.")
        section("Your portfolio and settings", "Your stocks, shares, average costs, cash, alerts, notes, journal, streaks and settings are stored on your devices and synced through your own private iCloud, so your iPhone, iPad, Mac and Apple Watch match and nothing is lost if you reinstall. Owlfolio can't read your iCloud data. If iCloud is off, everything stays on that device only.")
        section("Alerts sent while the app is closed", "If you allow notifications, Owlfolio's server receives your device's push token, your language, and the price alerts it should watch: each alert's ticker, price level and the wording of its notification. Never your holdings, amounts or name. It uses them only to check prices and send your alerts through Apple's push service. They're removed when you delete the alerts or all your data, and when the token stops working, for example after you delete the app.")
        section("Market data and company logos", "To show prices, charts and exchange rates, Owlfolio asks its own server, which gets them from a market data provider. To show company logos, the app asks a logo service for the ticker's image. These requests contain ticker symbols only. Like any internet request, they reveal your IP address to the server that answers; we don't store it.")
        section("Ask Dippy", "Ask Dippy runs on Apple's on-device model where your device supports it. Your questions and answers stay on your device.")
        section("Your account, if you make one", "Signing in is optional. Sign in with Apple and Google keep your name and email on your device. An Owlfolio email account is stored on our server: your email, your name if you give one, and your password, salted and hashed so no one can read it, plus sign-in sessions. We keep it until you delete your account.")
        section("The Flock, if you allow it", "Only if you agree, which you're asked once in the intro: each alert's ticker, type and price levels, your votes and check-ins, and the share each stock has in your portfolio, with a random ID. Never your name, amounts or contact details. It's stored in Apple's CloudKit. The legal basis is your consent, which you can withdraw in Settings at any time, removing what you shared.")
        section("Purchases", "Subscriptions are handled by Apple. Owlfolio never sees your payment details. Pro works on every device signed in to the same Apple Account.")
        section("No tracking", "Owlfolio doesn't track you across apps or websites, doesn't use advertising identifiers, and contains no third-party analytics or advertising code.")
        section("Your rights", "You can see and export everything Owlfolio stores (Settings → Your Data → Export My Data), correct it in the app, and delete all of it, on every device and on our server, with Delete All My Data. You can withdraw consent to the Flock at any time, and you can complain to your data protection authority.")
        section("Children", "Owlfolio isn't made for children under 16 and doesn't knowingly collect their data.")
        section("Changes", "If this policy changes, the new version appears here and in the app, with its date.")
        section("Not advice", "Owlfolio is not a broker and doesn't give investment advice. Odds, crowd data and signals are information, not recommendations.")
      }
      .padding(20)
      .frame(maxWidth: 700, alignment: .leading)
      .frame(maxWidth: .infinity)
      .dipwiseNoSideScroll()
    }
    .background(Palette.canvas)
    .navigationTitle("Privacy Policy")
    #if os(iOS)
    .navigationBarTitleDisplayMode(.inline)
    #endif
  }

  private func section(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title)
        .font(.title3.bold())
        .accessibilityAddTraits(.isHeader)
      Text(body)
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
