import SwiftUI

/// Alerts that fired and are waiting for an answer, in one quiet card. Each row can be settled ("Seen") or left on
/// so it fires again the next time the price comes back ("Keep Watching").
struct FiredAlertsCard: View {
  var alerts: [PriceAlert]
  var quotes: [String: Quote]
  var seen: (PriceAlert) -> Void
  var keepWatching: (PriceAlert) -> Void
  var open: (PriceAlert) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Label(alerts.count == 1 ? "Dippy caught one" : "Dippy caught \(alerts.count)", systemImage: "bell.badge.fill")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
        .symbolEffect(.bounce, options: .nonRepeating)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 4)
      ForEach(alerts) { alert in
        row(alert)
        if alert.id != alerts.last?.id {
          Divider().padding(.leading, 66)
        }
      }
    }
    .padding(.bottom, 4)
    .cardStyle()
  }

  private func row(_ alert: PriceAlert) -> some View {
    HStack(spacing: 12) {
      Button {
        open(alert)
      } label: {
        HStack(spacing: 12) {
          TickerBadge(symbol: alert.symbol, size: 38)
          VStack(alignment: .leading, spacing: 2) {
            Text("\(alert.symbol) · \(alert.kind.title)")
              .font(.subheadline.weight(.semibold))
              .fixedSize(horizontal: false, vertical: true)
            Text(firedLine(alert))
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
          Spacer(minLength: 4)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityHint("Opens the stock")
      Button {
        keepWatching(alert)
      } label: {
        Label("Keep Watching", systemImage: "binoculars.fill")
          .labelStyle(.iconOnly)
          .frame(width: 44, height: 44)
          .background(Palette.buy.opacity(0.14), in: .circle)
          .contentShape(.circle)
      }
      .buttonStyle(.plain)
      .foregroundStyle(Palette.buy)
      .help("Keep watching: fires again next time")
      Button {
        seen(alert)
      } label: {
        Text("Seen")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Palette.onTint)
          .padding(.horizontal, 16)
          .frame(minHeight: 44)
          .background(Palette.buy, in: .capsule)
          .contentShape(.capsule)
      }
      .buttonStyle(.plain)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
  }

  private func firedLine(_ alert: PriceAlert) -> String {
    let when = (alert.triggeredAt ?? .now).formatted(.relative(presentation: .named))
    guard let price = alert.triggeredPrice, let quote = quotes[alert.symbol] else { return String(localized: "Fired \(when)") }
    return String(localized: "Fired \(when) at \(quote.formatted(price))")
  }
}
