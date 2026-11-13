import SwiftUI

/// The top of Home before the user owns anything: the same navy card whether they skipped the intro or already watch
/// a few stocks, so Home always starts the same way.
struct FirstPositionCard: View {
  var greeting: String
  var stats: [HeroStat]
  var title: LocalizedStringKey = "Add your first stock to your portfolio"
  var message: LocalizedStringKey = "Enter the shares you own and Dippy tracks your value, returns, and dividends."
  var buttonTitle: LocalizedStringKey = "Add to Portfolio"
  var addPosition: () -> Void
  var importPortfolio: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack(alignment: .top, spacing: 12) {
        VStack(alignment: .leading, spacing: 6) {
          Text(greeting)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.8))
          Text(title)
            .font(.title2.bold())
            .fixedSize(horizontal: false, vertical: true)
          Text(message)
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        LivelyOwl()
          .frame(width: 70, height: 80)
          .padding(.top, 6)
      }

      Button(action: addPosition) {
        Label(buttonTitle, systemImage: "plus")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 6)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(Palette.buy)
      .foregroundStyle(Brand.owlInk)

      Button(action: importPortfolio) {
        Label("Import from Broker or CSV", systemImage: "tray.and.arrow.down")
          .font(.subheadline.weight(.semibold))
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(.plain)
      .foregroundStyle(.white.opacity(0.85))
      .padding(.top, -6)

      if !stats.isEmpty {
        HStack(spacing: 10) {
          ForEach(stats) { stat in
            HeroStatTile(stat: stat)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(20)
    .heroCardStyle()
  }
}
