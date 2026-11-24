import SwiftData
import SwiftUI

/// Pick one of the watched stocks and enter how many shares you own.
struct AddPositionSheet: View {
  /// Called when the user wants a stock that isn't on their watchlist yet.
  var searchOther: () -> Void
  @State private var showsImport = false
  @State private var path: [Holding] = []

  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack(path: $path) {
      Group {
      List {
        Group {
          Section {
            ForEach(holdings) { holding in
              #if os(macOS)
              Button {
                path.append(holding)
              } label: {
                HStack(spacing: 12) {
                  TickerBadge(symbol: holding.symbol, size: 40)
                  VStack(alignment: .leading, spacing: 2) {
                    Text(holding.symbol)
                      .font(.headline)
                    Text(holding.name)
                      .font(.subheadline)
                      .foregroundStyle(Palette.secondaryText)
                      .lineLimit(1)
                  }
                  .layoutPriority(1)
                  Spacer(minLength: 8)
                  if let quote = quotes[holding.symbol] {
                    Text(quote.formatted(quote.price))
                      .font(.subheadline.weight(.semibold).monospacedDigit())
                      .lineLimit(1)
                      .dipwiseScale(0.5)
                      .fixedSize()
                  }
                }
                // The whole row clicks on the Mac, not just its text.
                .contentShape(.rect)
              }
              .buttonStyle(.plain)
              #else
              NavigationLink(value: holding) {
                HStack(spacing: 12) {
                  TickerBadge(symbol: holding.symbol, size: 40)
                  VStack(alignment: .leading, spacing: 2) {
                    Text(holding.symbol)
                      .font(.headline)
                    Text(holding.name)
                      .font(.subheadline)
                      .foregroundStyle(Palette.secondaryText)
                      .lineLimit(1)
                  }
                  .layoutPriority(1)
                  Spacer(minLength: 8)
                  if let quote = quotes[holding.symbol] {
                    Text(quote.formatted(quote.price))
                      .font(.subheadline.weight(.semibold).monospacedDigit())
                      .lineLimit(1)
                      .dipwiseScale(0.5)
                      .fixedSize()
                  }
                  DisclosureChevron()
                }
              }
              .navigationLinkIndicatorVisibility(.hidden)
              #endif
            }
          } header: {
            Text("Stocks you watch")
          } footer: {
            Text("Choose a stock you own. Dippy will track its value, returns, and dividends.")
          }

          Section {
            Button("Import from Broker", systemImage: "tray.and.arrow.down") { showsImport = true }
            Button("Search for Another Stock", systemImage: "magnifyingglass") {
              dismiss()
              searchOther()
            }
          }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .navigationTitle("Add to Portfolio")
      .dipwiseMacSheet(width: 520, height: 600)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
      .dipwiseSheet(isPresented: $showsImport, onDismiss: {
        if holdings.contains(where: \.isOwned) { dismiss() }
      }) {
        ImportPortfolioView()
      }
      .navigationDestination(for: Holding.self) { holding in
        PositionForm(holding: holding) { dismiss() }
      }
      }
      .dipwiseSheetBars()
    }
  }
}
