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
    let shares = purchases.reduce(0) { $0 + $1.shares }
    let paid = purchases.filter { $0.price > 0 }
    let paidShares = paid.reduce(0) { $0 + $1.shares }
    return (shares, paidShares > 0 ? paid.reduce(0) { $0 + $1.shares * $1.price } / paidShares : 0)
  }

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
        LabeledContent("Shares", value: entry.lotTotals.shares.formatted(.number.precision(.fractionLength(0...6))))
        LabeledContent("Average cost", value: entry.lotTotals.average > 0 ? format(entry.lotTotals.average) : "—")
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
        if entry.purchases.isEmpty {
          Text("Set shares to 0 to just watch \(symbol). Owlfolio never connects to your broker.")
        } else {
          Text("Worked out from your purchases below.")
        }
      }
    }
    Section {
      ForEach(entry.purchases) { purchase in
        HStack {
          VStack(alignment: .leading, spacing: 2) {
            Text(purchase.date, format: .dateTime.day().month().year())
              .font(.body.weight(.semibold))
            Text("\(purchase.shares.formatted(.number.precision(.fractionLength(0...6)))) shares")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
          }
          Spacer()
          Text(purchase.price > 0 ? format(purchase.price) : "—")
            .font(.body.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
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
      Button("Add Purchase", systemImage: "plus.circle.fill") {
        showsAddPurchase = true
      }
    } header: {
      Text("Individual Purchases")
    } footer: {
      Text("Keep every buy with its date and price, and the shares and average cost add up on their own.")
    }
  }
}

extension View {
  /// The Add Purchase sheet for ``PositionSections``. Attach it to the Form, never to rows inside it.
  func purchaseSheet(isPresented: Binding<Bool>, symbol: String, entry: Binding<PositionEntry>) -> some View {
    dipwiseSheet(isPresented: isPresented) {
      PurchaseEditor(symbol: symbol) { purchase in
        withAnimation(.smooth) {
          // The first purchase keeps what was typed so far as the opening lot, so the totals never drop.
          if entry.wrappedValue.purchases.isEmpty, let shares = entry.wrappedValue.shares, shares > 0 {
            entry.wrappedValue.purchases = [Holding.Purchase(date: entry.wrappedValue.firstDate, shares: shares, price: entry.wrappedValue.averageCost ?? 0)]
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

/// One new purchase: when, how many shares, and the price per share.
struct PurchaseEditor: View {
  var symbol: String
  var onAdd: (Holding.Purchase) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var date = Date.now
  @State private var sharesText = ""
  @State private var priceText = ""

  private var shares: Double? { PositionForm.number(sharesText) }
  private var price: Double? { PositionForm.number(priceText) }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
          LabeledContent("Shares") {
            TextField("0", text: $sharesText)
              .keyboardType(.decimalPad)
              .keyboardDoneButton()
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("Price per share") {
            TextField("Optional", text: $priceText)
              .keyboardType(.decimalPad)
              .multilineTextAlignment(.trailing)
          }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .navigationTitle("Add Purchase")
      .navigationBarTitleDisplayMode(.inline)
      .dipwiseSheetClose { dismiss() }
      .dipwiseSheetConfirm("Add", isDisabled: (shares ?? 0) <= 0) {
        onAdd(Holding.Purchase(date: date, shares: shares ?? 0, price: max(0, price ?? 0)))
        dismiss()
      }
      .dipwiseSheetBars()
    }
  }
}
