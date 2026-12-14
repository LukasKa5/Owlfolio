import SwiftData
import SwiftUI

struct PositionEditorView: View {
  var holding: Holding
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack { Group {
      PositionForm(holding: holding, showsCancel: true) { dismiss() }
    }.dipwiseSheetBars() }
  }
}

/// Shares and average cost for one stock. Use inside a navigation stack.
struct PositionForm: View {
  @Bindable var holding: Holding
  var showsCancel = false
  var onDone: () -> Void

  @Environment(\.modelContext) private var modelContext
  @State private var entry = PositionEntry()
  @State private var showsAddPurchase = false
  @State private var showsRemoveConfirmation = false

  private func removePosition() {
    withAnimation(.smooth) {
      holding.purchasesData = nil
      holding.shares = 0
      holding.averageCost = 0
    }
    // Kept only for this position: with no watchlist place and no alerts, nothing is left to keep.
    if !holding.isWatched && (holding.alerts ?? []).isEmpty {
      modelContext.delete(holding)
    }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    onDone()
  }

  var body: some View {
    Form {
      Group {
        Section {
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
          }
        }
        PositionSections(symbol: holding.symbol, entry: $entry, showsAddPurchase: $showsAddPurchase)
        // One clear place to take a position off, on every device, the way Settings ends a page with its red action:
        // the shares and transactions go, the stock and its alerts stay on the watchlist.
        if holding.isOwned {
          Section {
            Button("Remove Position", systemImage: "minus.circle", role: .destructive) { showsRemoveConfirmation = true }
              .foregroundStyle(Palette.loss)
              .confirmationDialog("Remove your \(holding.symbol) position?", isPresented: $showsRemoveConfirmation,
                                  titleVisibility: .visible) {
                Button("Remove Position", role: .destructive) { removePosition() }
              } message: {
                Text(holding.isWatched ? "Your shares and transactions are removed. \(holding.symbol) and its alerts stay on your watchlist." : "Your shares and transactions are removed. Any alerts on \(holding.symbol) stay on.")
              }
          }
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    .purchaseSheet(isPresented: $showsAddPurchase, symbol: holding.symbol, entry: $entry)
    .navigationTitle("Position")
    .navigationBarTitleDisplayMode(.inline)
    .modifier(OptionalSheetClose(isShown: showsCancel, close: onDone))
    .dipwiseSheetConfirm("Save", isDisabled: !entry.isValid) {
      entry.apply(to: holding)
      try? modelContext.save()
      SnapshotPublisher.publish(context: modelContext)
      onDone()
    }
    .onAppear { entry = PositionEntry(holding: holding) }
  }
}

/// What someone types about a position: either shares and an average cost, or individual purchases. The same
/// everywhere a position is entered: adding a new stock, adding to the portfolio, and editing a position.
struct PositionEntry {
  var sharesText = ""
  var costText = ""
  var purchases: [Holding.Purchase] = []
  var firstDate = Date.now

  init() {}

  init(holding: Holding) {
    purchases = holding.purchases
    firstDate = holding.addedAt
    sharesText = holding.shares > 0 ? holding.shares.formatted(.number.precision(.fractionLength(0...6)).grouping(.never)) : ""
    costText = holding.averageCost > 0 ? holding.averageCost.formatted(.number.precision(.fractionLength(2)).grouping(.never)) : ""
  }

  var shares: Double? { PositionForm.number(sharesText) }
  var averageCost: Double? { PositionForm.number(costText) }

  /// The totals the purchases add up to, shown instead of the two fields once there are purchases.
  var lotTotals: (shares: Double, average: Double) {
    let ledger = Holding.Ledger(purchases)
    return (ledger.shares, ledger.averageCost)
  }

  /// What the transactions come to, sells and fees included.
  var ledger: Holding.Ledger { Holding.Ledger(purchases) }

  /// What's wrong with the shares, if anything: Save stays off until it's fixed.
  var sharesProblem: LocalizedStringKey? {
    let text = sharesText.trimmingCharacters(in: .whitespaces)
    guard purchases.isEmpty, !text.isEmpty else { return nil }
    guard let shares, shares.isFinite else { return "Enter the number of shares as a number, like 12 or 12.5." }
    if shares < 0 { return "Shares can't be negative. If you sold some, enter how many you still own." }
    if shares > 1_000_000_000 { return "That's more shares than anyone holds. Check the number." }
    return nil
  }

  var costProblem: LocalizedStringKey? {
    let text = costText.trimmingCharacters(in: .whitespaces)
    guard purchases.isEmpty, !text.isEmpty else { return nil }
    guard let averageCost, averageCost.isFinite else { return "Enter the price you paid per share, like 182.50." }
    if averageCost < 0 { return "The price you paid can't be negative." }
    if averageCost > 10_000_000 { return "That's more than any share costs. Enter the price per share, not the total." }
    return nil
  }

  var isValid: Bool { sharesProblem == nil && costProblem == nil }
  var ownsShares: Bool { purchases.isEmpty ? (shares ?? 0) > 0 : lotTotals.shares > 0 }

  func apply(to holding: Holding) {
    if purchases.isEmpty {
      holding.purchasesData = nil
      holding.shares = max(0, shares ?? 0)
      holding.averageCost = max(0, averageCost ?? 0)
    } else {
      holding.purchases = purchases
    }
    // Numbers typed now already reflect every split so far.
    holding.splitsAppliedThrough = .now
  }
}

/// The two parts of entering a position, as Form sections: the totals (typed, or added up from the purchases), and
/// the individual purchases, each swipeable away.
struct PositionSections: View {
  var symbol: String
  @Binding var entry: PositionEntry
  /// Owned by the screen around the form: a sheet presented from inside a Form's rows closes as soon as the rows
  /// change, which they do the moment the first purchase is added.
  @Binding var showsAddPurchase: Bool
  @Environment(QuoteStore.self) private var quotes

  private func format(_ value: Double) -> String {
    quotes.quotes[symbol]?.formatted(value) ?? value.formatted(.number.precision(.fractionLength(2)))
  }

  /// The stock's own currency when it differs from the user's, so typed prices are never in the wrong one.
  private var tradingCurrency: String? {
    guard let currency = quotes.quotes[symbol]?.currency, currency != quotes.baseCurrency else { return nil }
    return currency
  }

  /// A cost far from today's price is allowed (it happens), but usually means a split or a total typed as a price.
  private var costHint: String? {
    guard entry.costProblem == nil, let averageCost = entry.averageCost, averageCost > 0,
          let price = quotes.quotes[symbol]?.price, price > 0 else { return nil }
    let ratio = averageCost / price
    guard ratio > 8 || ratio < 1 / 8 else { return nil }
    let now = quotes.quotes[symbol]?.formatted(price) ?? price.formatted()
    return ratio > 8
      ? String(localized: "That's far above today's price of \(now). Enter the price per share, not the total. If the stock split since you bought, divide by the split, for example by 10 after a 10-for-1 split.")
      : String(localized: "That's far below today's price of \(now). If the stock had a reverse split since you bought, multiply by it.")
  }

  var body: some View {
    Section {
      if entry.purchases.isEmpty {
        LabeledContent("Shares") {
          TextField("0", text: $entry.sharesText)
            .keyboardType(.decimalPad)
            .keyboardDoneButton()
            .multilineTextAlignment(.trailing)
        }
        LabeledContent("Average cost") {
          TextField("Optional", text: $entry.costText)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
        }
      } else {
        let ledger = entry.ledger
        LabeledContent("Shares", value: ledger.shares.formatted(.number.precision(.fractionLength(0...6))))
        LabeledContent("Average cost", value: ledger.averageCost > 0 ? format(ledger.averageCost) : "—")
        if ledger.hasSells {
          LabeledContent("Realized gain") {
            Text((ledger.realizedGain >= 0 ? "+" : "") + format(ledger.realizedGain))
              .foregroundStyle(ledger.realizedGain >= 0 ? Palette.gain : Palette.loss)
              .monospacedDigit()
          }
        }
        if ledger.fees > 0 {
          LabeledContent("Fees paid", value: format(ledger.fees))
        }
      }
    } footer: {
      VStack(alignment: .leading, spacing: 6) {
        if let problem = entry.sharesProblem {
          Label(problem, systemImage: "exclamationmark.circle.fill").foregroundStyle(Palette.sell)
        }
        if let problem = entry.costProblem {
          Label(problem, systemImage: "exclamationmark.circle.fill").foregroundStyle(Palette.sell)
        } else if let costHint {
          Label(costHint, systemImage: "info.circle.fill").foregroundStyle(Palette.amberText)
        }
        if let currency = tradingCurrency {
          Text("Enter prices in \(currency), the currency \(symbol) trades in. Owlfolio shows them in your own currency.")
        }
        if entry.purchases.isEmpty {
          Text("Set shares to 0 to just watch \(symbol). Owlfolio never connects to your broker.")
        } else {
          Text("Worked out from your transactions below: sells take the oldest shares first (FIFO), and fees count in the cost.")
        }
      }
    }
    Section {
      ForEach(entry.purchases) { purchase in
        HStack(spacing: 12) {
          Text(purchase.isSell ? "Sell" : "Buy")
            .font(.caption.weight(.bold))
            .foregroundStyle(purchase.isSell ? Palette.sell : Palette.buy)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background((purchase.isSell ? Palette.sell : Palette.buy).opacity(0.14), in: .capsule)
            .fixedSize()
          VStack(alignment: .leading, spacing: 2) {
            Text(purchase.date, format: .dateTime.day().month().year())
              .font(.body.weight(.semibold))
            Text(purchase.fee > 0
                 ? String(localized: "\(purchase.shares.formatted(.number.precision(.fractionLength(0...6)))) shares · \(format(purchase.fee)) fee")
                 : String(localized: "\(purchase.shares.formatted(.number.precision(.fractionLength(0...6)))) shares"))
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
          }
          Spacer()
          Text(purchase.price > 0 ? format(purchase.price) : "—")
            .font(.body.monospacedDigit())
          #if os(macOS)
          // A Mac has no swipe: a red delete button on every purchase, right where the eye ends.
          Button("Delete Purchase", systemImage: "trash", role: .destructive) {
            withAnimation(.smooth) { entry.purchases.removeAll { $0.id == purchase.id } }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(.borderless)
          .foregroundStyle(.red)
          .help("Delete this purchase")
          .padding(.leading, 6)
          #endif
        }
        #if os(iOS)
        .accessibilityElement(children: .combine)
        #endif
        // Swipe to delete, like an alert in the app's lists.
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
          Button("Delete", systemImage: "trash", role: .destructive) {
            withAnimation(.smooth) { entry.purchases.removeAll { $0.id == purchase.id } }
          }
          // Red like every other delete in the app; inside a form the app's green tint would otherwise color it.
          .tint(.red)
        }
        .contextMenu {
          Button("Delete", systemImage: "trash", role: .destructive) {
            withAnimation(.smooth) { entry.purchases.removeAll { $0.id == purchase.id } }
          }
        }
      }
      Button("Add Transaction", systemImage: "plus.circle.fill") {
        showsAddPurchase = true
      }
    } header: {
      Text("Transactions")
    } footer: {
      Text("Keep every buy and sell with its date, price and fee. Shares, average cost and realized gains add up on their own.")
    }
  }
}

extension View {
  /// The Add Purchase sheet for ``PositionSections``. Attach it to the Form, never to rows inside it.
  func purchaseSheet(isPresented: Binding<Bool>, symbol: String, entry: Binding<PositionEntry>) -> some View {
    dipwiseSheet(isPresented: isPresented) {
      PurchaseEditor(symbol: symbol, existing: entry.wrappedValue.purchases, openingShares: entry.wrappedValue.purchases.isEmpty ? entry.wrappedValue.shares ?? 0 : 0) { purchase in
        withAnimation(.smooth) {
          // The first purchase keeps what was typed so far as the opening lot, so the totals never drop.
          if entry.wrappedValue.purchases.isEmpty, let shares = entry.wrappedValue.shares, shares > 0 {
            // Dated no later than this transaction, so a sell always finds the shares it sells.
            entry.wrappedValue.purchases = [Holding.Purchase(date: min(entry.wrappedValue.firstDate, purchase.date.addingTimeInterval(-1)),
                                                             shares: shares, price: entry.wrappedValue.averageCost ?? 0)]
          }
          entry.wrappedValue.purchases.append(purchase)
        }
      }
    }
  }
}

extension PositionForm {
  /// "12,5" or "12.5" or "1,200", whatever the person's locale and habit.
  static func number(_ text: String) -> Double? {
    let trimmed = text.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty else { return nil }
    if let value = try? Double(trimmed, format: .number) { return value }
    return Double(trimmed.replacingOccurrences(of: ",", with: "."))
  }
}

/// One new transaction: buy or sell, when, how many shares, the price per share and the fee.
struct PurchaseEditor: View {
  var symbol: String
  /// The transactions so far, so a sell can't take more shares than were held on its date.
  var existing: [Holding.Purchase] = []
  /// Shares typed as a total before any transaction was kept, held from before every date.
  var openingShares: Double = 0
  var onAdd: (Holding.Purchase) -> Void
  @Environment(\.dismiss) private var dismiss
  @Environment(QuoteStore.self) private var quotes
  @State private var kind: Holding.Purchase.Kind = .buy
  @State private var date = Date.now
  @State private var sharesText = ""
  @State private var priceText = ""
  @State private var feeText = ""

  private var shares: Double? { PositionForm.number(sharesText) }
  private var price: Double? { PositionForm.number(priceText) }
  private var fee: Double? { PositionForm.number(feeText) }

  /// The shares held at the end of the chosen day, before this transaction.
  private var heldThen: Double {
    let end = Calendar.current.startOfDay(for: date).addingTimeInterval(86_400)
    return openingShares + Holding.Ledger.shares(in: existing, through: end)
  }

  private var sellProblem: String? {
    guard kind == .sell, let shares, shares > 0, shares > heldThen + 1e-9 else { return nil }
    let held = heldThen.formatted(.number.precision(.fractionLength(0...6)))
    return String(localized: "You held \(held) shares on that day. Add the buy first, or pick a later date.")
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Picker("Type", selection: $kind) {
            Text("Buy").tag(Holding.Purchase.Kind.buy)
            Text("Sell").tag(Holding.Purchase.Kind.sell)
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
          LabeledContent("Shares") {
            TextField("0", text: $sharesText)
              .keyboardType(.decimalPad)
              .keyboardDoneButton()
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("Price per share") {
            TextField(kind == .sell ? "Required" : "Optional", text: $priceText)
              .keyboardType(.decimalPad)
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("Fee") {
            TextField("0", text: $feeText)
              .keyboardType(.decimalPad)
              .multilineTextAlignment(.trailing)
          }
        } footer: {
          VStack(alignment: .leading, spacing: 6) {
            if let sellProblem {
              Label(sellProblem, systemImage: "exclamationmark.circle.fill").foregroundStyle(Palette.sell)
            }
            if let currency = quotes.quotes[symbol]?.currency, currency != quotes.baseCurrency {
              Text("The price and fee in \(currency), as your broker shows them for \(symbol).")
            }
          }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .navigationTitle("Add Transaction")
      .navigationBarTitleDisplayMode(.inline)
      .dipwiseSheetClose { dismiss() }
      .dipwiseSheetConfirm("Add", isDisabled: (shares ?? 0) <= 0 || sellProblem != nil || (kind == .sell && (price ?? 0) <= 0)) {
        onAdd(Holding.Purchase(date: date, shares: shares ?? 0, price: max(0, price ?? 0), kind: kind, fee: max(0, fee ?? 0)))
        dismiss()
      }
      .dipwiseSheetBars()
    }
  }
}
