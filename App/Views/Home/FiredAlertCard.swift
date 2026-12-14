import SwiftUI

/// Alerts that fired in the last week and haven't been looked at yet, as one short row on Home, however many there
/// are: the logos of the stocks, what fired, and a tap to the alert history, where each one can be turned back on or
/// deleted. Home stays the same size whether one alert fired or thirty.
struct FiredAlertsBanner: View {
  var alerts: [PriceAlert]
  var open: () -> Void

  private var symbols: [String] {
    var seen = Set<String>()
    return alerts.map(\.symbol).filter { seen.insert($0).inserted }
  }

  private var title: String {
    alerts.count == 1
      ? String(localized: "\(alerts[0].symbol) hit your \(alerts[0].kind.title.lowercased())")
      : String(localized: "Your alerts fired")
  }

  private var subtitle: String {
    if alerts.count == 1 {
      let when = (alerts[0].triggeredAt ?? .now).formatted(.relative(presentation: .named))
      return String(localized: "Fired \(when). Decide what's next.")
    }
    let names = symbols.prefix(3).formatted(.list(type: .and))
    return symbols.count > 3
      ? String(localized: "\(names) and others. Decide what's next.")
      : String(localized: "\(names). Decide what's next.")
  }

  var body: some View {
    Button(action: open) {
      HStack(spacing: 14) {
        // Up to three logos, overlapping like a stack of notifications.
        ZStack(alignment: .leading) {
          // Drawn last to first, so the first stock's logo sits on top and nothing shows through it.
          ForEach(Array(symbols.prefix(3).enumerated()).reversed(), id: \.element) { index, symbol in
            // A ring in the card's colour that follows the tile's own rounded corners, so the overlap reads as a
            // stack of app icons instead of a circle cut over a square.
            TickerBadge(symbol: symbol, size: 40)
              .padding(2)
              .background(Palette.card, in: .rect(cornerRadius: 42 * 0.3, style: .continuous))
              .offset(x: CGFloat(index) * 22)
          }
        }
        .frame(width: 44 + CGFloat(min(symbols.count, 3) - 1) * 22, alignment: .leading)
        .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Label(title, systemImage: "bell.badge.fill")
            .labelStyle(BannerTitleLabelStyle())
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
          Text(subtitle)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 4)
        DisclosureChevron()
      }
      .padding(16)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .cardStyle()
    .accessibilityElement(children: .combine)
    .accessibilityHint("Opens your alert history")
  }
}

/// The bell in green before the title, sized with the text.
private struct BannerTitleLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      configuration.icon
        .foregroundStyle(Palette.buy)
        .symbolEffect(.bounce, options: .nonRepeating)
      configuration.title
    }
  }
}
