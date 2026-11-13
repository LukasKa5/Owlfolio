import SwiftUI

/// Dipwise's privacy policy, readable inside the app. The same text is in Marketing/AppStore/PrivacyPolicy.md for hosting.
struct PrivacyPolicyView: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        Text("Owlfolio is built so your money stays your business. There are no ads, no trackers, and no data sales.")
          .font(.headline)
        section("Who is responsible", "Owlfolio is made by Lukáš Kaniansky, who is the controller of your data under the GDPR. Write to us from Settings → Contact Support.")
        section("What Owlfolio stores", "Your stocks, shares, average costs, cash, alerts, notes, journal, streaks, and settings. They're kept on your devices and in your own private iCloud, so your iPhone, iPad, Mac, and Apple Watch show the same Owlfolio. Owlfolio can't read your iCloud data.")
        section("Your account, if you make one", "Signing in is optional. With Sign in with Apple, Google, or email, Owlfolio keeps your name, email, and a sign-in token, used only to identify your account. We keep it until you delete your account.")
        section("What the Flock shares, if you allow it", "Only if you agree, which you're asked once in the intro: each alert's ticker, type, and price levels, and the percentage each stock is of your portfolio, with a random ID. Never your name, amounts, or contact details. The legal basis is your consent, which you can withdraw in Settings at any time, removing what you shared.")
        section("Market data", "To show prices, Owlfolio requests quotes for the tickers you follow from a market data provider. Those requests contain ticker symbols only.")
        section("Purchases", "Subscriptions are handled by Apple. Owlfolio never sees your payment details. Pro works on every device signed in to the same Apple Account, without a Owlfolio account.")
        section("No tracking", "Owlfolio does not track you across apps or websites, does not use advertising identifiers, and does not include third-party analytics.")
        section("Your rights", "You can see and export everything Owlfolio stores (Settings → Your Data → Export My Data), correct it in the app, and delete all of it, everywhere, with Delete All My Data. You can also complain to your data protection authority.")
        section("Not advice", "Owlfolio is not a broker and does not give investment advice. Odds, crowd statistics, and signals are information, not recommendations.")
        Text("Questions? Contact us from Settings → Contact Support.")
          .font(.footnote)
          .foregroundStyle(Palette.secondaryText)
      }
      .padding(20)
      .frame(maxWidth: 700, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .navigationTitle("Privacy Policy")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func section(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title)
        .font(.title3.bold())
      Text(body)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
