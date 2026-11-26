import SwiftUI

/// Log what you did after an alert fired.
struct JournalSheet: View {
  var alert: PriceAlert
  var quote: Quote?
  /// The answer already picked on Home's card, like Bought.
  var initialAction: JournalAction? = nil
  @Environment(\.dismiss) private var dismiss
  @Environment(ProgressStore.self) private var progress
  @State private var action: JournalAction?
  @State private var price: Double?

  var body: some View {
    NavigationStack {
      Group {
      Form {
        Group {
        Section {
          HStack(spacing: 14) {
            TickerBadge(symbol: alert.symbol, size: 44)
            VStack(alignment: .leading, spacing: 3) {
              Text(alert.symbol)
                .font(.headline)
              Text(alert.summary(for: quote))
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
              if let triggered = alert.triggeredPrice {
                Text("Fired at \(quote?.formatted(triggered) ?? triggered.formatted())")
                  .font(.subheadline.weight(.semibold))
                  .foregroundStyle(alert.kind.side.color)
              }
            }
          }
          .padding(.vertical, 4)
          .accessibilityElement(children: .combine)
        }
        Section("What did you do?") {
          LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(JournalAction.allCases) { option in
              Button {
                withAnimation(.snappy) { action = option }
              } label: {
                Label(option.title, systemImage: option.systemImage)
                  .font(.headline)
                  .frame(maxWidth: .infinity, minHeight: 50)
                  .background(action == option ? AnyShapeStyle(.tint) : AnyShapeStyle(Palette.canvas), in: .rect(cornerRadius: 14, style: .continuous))
                  .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                      .strokeBorder(action == option ? AnyShapeStyle(.clear) : AnyShapeStyle(.separator), lineWidth: 1)
                  }
                  .foregroundStyle(action == option ? AnyShapeStyle(Palette.onTint) : AnyShapeStyle(.primary))
                  .contentShape(.rect(cornerRadius: 14))
              }
              .buttonStyle(.plain)
              .accessibilityAddTraits(action == option ? .isSelected : [])
            }
          }
          .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        }
        if action?.needsPrice == true {
          Section {
            TextField("Price", value: $price, format: .number.precision(.fractionLength(2)))
              .keyboardType(.decimalPad)
              .keyboardDoneButton()
          } header: {
            Text("At what price?")
          } footer: {
            Text("Owlfolio compares this with today's price so you can see how your decisions worked out.")
          }
        }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .navigationTitle("Dip Journal")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            let isNew = alert.journalAction == nil
            if let action { AlertActions.log(action, for: alert, price: price) }
            if isNew { progress.record(.journal) }
            dismiss()
          }
          .disabled(action == nil)
        }
      }
      .onAppear {
        action = initialAction ?? alert.journalAction
        price = alert.journalPrice > 0 ? alert.journalPrice : alert.triggeredPrice
      }
      }
      .dipwiseSheetBars()
    }
  }
}
