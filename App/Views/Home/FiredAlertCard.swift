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
      Label(alerts.count == 1 ? "This alert fired. What next?" : "These alerts fired. What next?", systemImage: "bell.badge.fill")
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
    VStack(spacing: 10) {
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
    }
    .padding(.horizontal, 16)
    .padding(.top, 10)
    // Two plain choices, each saying what happens next.
    HStack(spacing: 10) {
      Button {
        seen(alert)
      } label: {
        VStack(spacing: 2) {
          Label("Done", systemImage: "checkmark")
            .font(.subheadline.weight(.semibold))
          Text("Turn this alert off")
            .font(.caption2)
            .foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(Palette.buy.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .foregroundStyle(Palette.buy)
      Button {
        keepWatching(alert)
      } label: {
        VStack(spacing: 2) {
          Label("Alert Me Again", systemImage: "arrow.clockwise")
            .font(.subheadline.weight(.semibold))
          Text("Next time it gets there")
            .font(.caption2)
            .foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(Palette.buy.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .foregroundStyle(Palette.buy)
    }
    .padding(.horizontal, 16)
    .padding(.bottom, 12)
    }
  }

  private func firedLine(_ alert: PriceAlert) -> String {
    let when = (alert.triggeredAt ?? .now).formatted(.relative(presentation: .named))
    guard let price = alert.triggeredPrice, let quote = quotes[alert.symbol] else { return String(localized: "Fired \(when)") }
    return String(localized: "Fired \(when) at \(quote.formatted(price))")
  }
}
