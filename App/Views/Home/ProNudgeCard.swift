import SwiftData
import SwiftUI

/// A quiet invitation to Pro on Home, for people who don't have it. It waits until someone has used Dipwise for a few
/// days, shows at most once a week, speaks about their own plan, and "Not now" puts it away for a week.
struct ProNudgeCard: View {
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @AppStorage("proNudge.firstSeen") private var firstSeen = 0.0
  @AppStorage("proNudge.hiddenUntil") private var hiddenUntil = 0.0
  @State private var showsPaywall = false

  static let quietDays = 3.0
  static let restDays = 7.0

  private var isDue: Bool {
    guard !subscription.isPro, firstSeen > 0 else { return false }
    let now = Date.now.timeIntervalSince1970
    return now - firstSeen > Self.quietDays * 86_400 && now > hiddenUntil
  }

  /// The closest plan that isn't reached yet, with its chance of being reached this month.
  private var closest: (symbol: String, chance: Double)? {
    holdings.flatMap(\.activeAlerts)
      .compactMap { alert -> (String, Double, Double)? in
        guard let quote = quotes[alert.symbol], let distance = alert.distance(for: quote), distance > 0,
              let odds = AlertOdds(rule: alert.rule, quote: quote) else { return nil }
        return (alert.symbol, odds.monthChance, distance)
      }
      .min { $0.2 < $1.2 }
      .map { ($0.0, $0.1) }
  }

  var body: some View {
    Group {
      if isDue {
        HStack(alignment: .top, spacing: 14) {
          LivelyOwl(hopsOnTap: false, mood: .calm)
            .frame(width: 46, height: 54)
          VStack(alignment: .leading, spacing: 8) {
            if let closest {
              Text("\(closest.symbol) has a \(closest.chance.formatted(.percent.precision(.fractionLength(0)))) chance of reaching your plan this month.")
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
              Text("Pro works out the odds for every plan, and watches as many stocks as you like.")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            } else {
              Text("Let Dippy watch more than prices")
                .font(.subheadline.weight(.semibold))
              Text("Pro adds unlimited alerts, your odds for every plan, and what the whole Flock is doing.")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 16) {
              Button("See Pro") { showsPaywall = true }
                .font(.subheadline.weight(.bold))
                .frame(minHeight: 44)
                .contentShape(.rect)
              Button("Not now") {
                withAnimation(.smooth) { hiddenUntil = Date.now.timeIntervalSince1970 + Self.restDays * 86_400 }
              }
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .frame(minHeight: 44)
              .contentShape(.rect)
            }
            .buttonStyle(.plain)
          }
          Spacer(minLength: 0)
        }
        .padding(16)
        .cardStyle(cornerRadius: 20)
        .transition(.opacity)
        .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
      }
    }
    .onAppear {
      if firstSeen == 0 { firstSeen = Date.now.timeIntervalSince1970 }
    }
  }
}
