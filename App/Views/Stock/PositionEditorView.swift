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
  // Text, not number fields: on the Mac a number field only hands over what was typed after Return, so clicking
  // Save straight after typing used to save nothing.
  @State private var sharesText = ""
  @State private var costText = ""

  private var shares: Double? { Self.number(sharesText) }
  private var averageCost: Double? { Self.number(costText) }

  /// "12,5" or "12.5" or "1,200", whatever the person's locale and habit.
  static func number(_ text: String) -> Double? {
    let trimmed = text.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty else { return nil }
    if let value = try? Double(trimmed, format: .number) { return value }
    return Double(trimmed.replacingOccurrences(of: ",", with: "."))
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
        Section {
          LabeledContent("Shares") {
            TextField("0", text: $sharesText)
              .keyboardType(.decimalPad)
              .keyboardDoneButton()
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("Average cost") {
            TextField("Optional", text: $costText)
              .keyboardType(.decimalPad)
              .multilineTextAlignment(.trailing)
          }
        } footer: {
          Text("Set shares to 0 to just watch \(holding.symbol). Owlfolio never connects to your broker.")
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    .navigationTitle("Position")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if showsCancel {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { onDone() }
        }
      }
      ToolbarItem(placement: .confirmationAction) {
        Button("Save") {
          holding.shares = max(0, shares ?? 0)
          holding.averageCost = max(0, averageCost ?? 0)
          try? modelContext.save()
          SnapshotPublisher.publish(context: modelContext)
          onDone()
        }
      }
    }
    .onAppear {
      sharesText = holding.shares > 0 ? holding.shares.formatted(.number.precision(.fractionLength(0...6)).grouping(.never)) : ""
      costText = holding.averageCost > 0 ? holding.averageCost.formatted(.number.precision(.fractionLength(2)).grouping(.never)) : ""
    }
  }
}
