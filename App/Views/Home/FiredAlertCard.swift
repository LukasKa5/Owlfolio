import SwiftUI

/// Alerts that fired and are waiting for an answer, in one card, each asking the only question that matters then:
/// what did you do? One tap answers it, and the answer goes straight into the Dip Journal, the way a good habit app
/// asks you to check in. "Bought" or "Sold" opens the journal to confirm the price, "Skipped" or "Held" is logged at
/// once, and "Not Yet" leaves the alert on to fire again the next time the price gets there.
struct FiredAlertsCard: View {
  var alerts: [PriceAlert]
  var quotes: [String: Quote]
  /// Logs a decision. Bought and sold come back here too, to open the journal for the price.
  var decide: (PriceAlert, JournalAction) -> Void
  var notYet: (PriceAlert) -> Void
  var turnOff: (PriceAlert) -> Void
  var open: (PriceAlert) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Label(alerts.count == 1 ? "Your alert fired" : "Your alerts fired", systemImage: "bell.badge.fill")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
        .symbolEffect(.bounce, options: .nonRepeating)
        .padding(.horizontal, 16)
        .padding(.top, 14)
      ForEach(alerts) { alert in
        row(alert)
          .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
        if alert.id != alerts.last?.id {
          Divider().padding(.leading, 16)
        }
      }
    }
    .padding(.bottom, 4)
    .cardStyle()
  }

  private func row(_ alert: PriceAlert) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        Button {
          open(alert)
        } label: {
          HStack(spacing: 12) {
            TickerBadge(symbol: alert.symbol, size: 40)
            VStack(alignment: .leading, spacing: 2) {
              Text("\(alert.symbol) · \(alert.kind.title)")
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
              Text(firedLine(alert))
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the stock")
        Menu {
          Button("Alert Me Again Next Time", systemImage: "arrow.clockwise") { notYet(alert) }
          Button("Turn Off Without Logging", systemImage: "bell.slash") { turnOff(alert) }
        } label: {
          Image(systemName: "ellipsis")
            .font(.body.weight(.semibold))
            .foregroundStyle(Palette.secondaryText)
            .frame(width: 36, height: 36)
            .contentShape(.rect)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel("More")
      }
      Text("What did you do?")
        .font(.subheadline.weight(.semibold))
      HStack(spacing: 8) {
        let acted: JournalAction = alert.kind.side == .buy ? .bought : .sold
        let passed: JournalAction = alert.kind.side == .buy ? .skipped : .held
        choice(acted.title, systemImage: acted.systemImage, isPrimary: true) { decide(alert, acted) }
        choice(passed.title, systemImage: passed.systemImage) { decide(alert, passed) }
        choice(String(localized: "Not Yet"), systemImage: "binoculars.fill") { notYet(alert) }
          .accessibilityHint("Keeps the alert on, so it fires again next time")
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }

  private func choice(_ title: String, systemImage: String, isPrimary: Bool = false, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 4) {
        Image(systemName: systemImage)
          .font(.body.weight(.semibold))
        Text(title)
          .font(.subheadline.weight(.semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .foregroundStyle(isPrimary ? AnyShapeStyle(Palette.onTint) : AnyShapeStyle(Palette.buy))
      .frame(maxWidth: .infinity, minHeight: 58)
      .background(isPrimary ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Palette.buy.opacity(0.12)),
                  in: .rect(cornerRadius: 14, style: .continuous))
      .contentShape(.rect(cornerRadius: 14))
    }
    .buttonStyle(.plain)
    .dipwiseHoverLift()
  }

  private func firedLine(_ alert: PriceAlert) -> String {
    let when = (alert.triggeredAt ?? .now).formatted(.relative(presentation: .named))
    guard let price = alert.triggeredPrice, let quote = quotes[alert.symbol] else { return String(localized: "Fired \(when)") }
    return String(localized: "Fired \(when) at \(quote.formatted(price))")
  }
}
