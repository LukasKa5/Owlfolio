import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Brings in an existing portfolio from a broker's CSV export, or from a screenshot of the broker's app.
struct ImportPortfolioView: View {
  private enum Phase {
    case choose
    case reading
    case checking(count: Int)
    case review
  }

  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var modelContext
  @Environment(QuoteStore.self) private var quotes
  @Query private var holdings: [Holding]
  @State private var phase: Phase = .choose
  @State private var positions: [ImportedPosition] = []
  @State private var errorMessage: String?
  @State private var showsFilePicker = false
  @State private var screenshot: PhotosPickerItem?

  private var included: [ImportedPosition] { positions.filter { $0.isIncluded && $0.symbol != nil } }

  var body: some View {
    NavigationStack {
      Group {
      Group {
        switch phase {
        case .choose: chooser
        case .reading: reading
        case .checking(let count): checking(count)
        case .review: review
        }
      }
      .background(Palette.canvas)
      .navigationTitle("Import Portfolio")
      .navigationBarTitleDisplayMode(.inline)
      .dipwiseSheetClose { dismiss() }
      .onChange(of: screenshot) {
        guard let screenshot else { return }
        self.screenshot = nil
        Task {
          guard let data = try? await screenshot.loadTransferable(type: Data.self) else {
            errorMessage = String(localized: "Couldn't open this image.")
            return
          }
          readScreenshot(data)
        }
      }
      .fileImporter(isPresented: $showsFilePicker, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText, .text, .pdf, .image]) { result in
        switch result {
        case .success(let url): read(url)
        case .failure(let error): errorMessage = error.localizedDescription
        }
      }
      }
      .dipwiseSheetBars()
    }
    // A list has no height of its own: without a window size the Mac sheet shrank until no stock showed.
    .dipwiseMacSheet(width: 600, height: 720)
  }

  // MARK: Choose

  /// One clear thing to do, choose the file, and the help tucked into three rows for the people who need it.
  private var chooser: some View {
    Form {
      Group {
        Section {
          VStack(spacing: 16) {
            Image(systemName: "doc.badge.arrow.up.fill")
              .font(.system(size: 34, weight: .medium))
              .foregroundStyle(.tint)
              .frame(width: 76, height: 76)
              .background(.tint.opacity(0.12), in: .rect(cornerRadius: 20, style: .continuous))
              .accessibilityHidden(true)
            VStack(spacing: 6) {
              Text("Add all your stocks at once")
                .font(.title3.bold())
              Text("Choose your broker's CSV export or PDF statement.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            Button {
              showsFilePicker = true
            } label: {
              Label("Choose File", systemImage: "folder")
                .frame(maxWidth: 280)
            }
            .buttonStyle(.dipwisePrimary)
            if let errorMessage {
              Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(Palette.loss)
            }
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 12)
        } footer: {
          Label("Files are read on this device. Owlfolio never connects to your broker.", systemImage: "lock.fill")
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
        }

        Section("Need a file?") {
          NavigationLink {
            BrokerGuide()
          } label: {
            Label("Export from your broker", systemImage: "building.columns")
          }
          NavigationLink {
            FileFormatGuide()
          } label: {
            Label("What the file looks like", systemImage: "tablecells")
          }
          NavigationLink {
            AIPromptGuide()
          } label: {
            Label("Let an AI make it", systemImage: "sparkles")
          }
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
  }

  private var reading: some View {
    VStack(spacing: 14) {
      ProgressView()
        .controlSize(.large)
      Text("Reading your positions…")
        .font(.headline)
      Text("Read on this device. Nothing is uploaded.")
        .font(.subheadline)
        .foregroundStyle(Palette.secondaryText)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func checking(_ count: Int) -> some View {
    VStack(spacing: 14) {
      ProgressView()
        .controlSize(.large)
      Text("Checking \(count) \(count == 1 ? "ticker" : "tickers")…")
        .font(.headline)
      Text("Matching each position with live prices.")
        .font(.subheadline)
        .foregroundStyle(Palette.secondaryText)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  // MARK: Review

  private var review: some View {
    let found = positions.filter { $0.symbol != nil }
    let missing = positions.filter { $0.symbol == nil }
    return List {
      Group {
        Section {
          ForEach($positions) { $position in
            if position.symbol != nil {
              ImportRow(position: $position, isUpdate: holdings.contains { $0.symbol == position.symbol })
            }
          }
        } header: {
          HStack {
            Text("Found \(found.count) \(found.count == 1 ? "position" : "positions")")
            Spacer()
            let allOn = found.allSatisfy(\.isIncluded)
            Button(allOn ? "Select None" : "Select All") {
              withAnimation(.snappy) {
                for index in positions.indices where positions[index].symbol != nil { positions[index].isIncluded = !allOn }
              }
            }
            .font(.subheadline.weight(.semibold))
            .textCase(nil)
            .frame(minHeight: 44)
            .contentShape(.rect)
          }
        } footer: {
          Text("Tick the positions you want to add. Stocks you already watch get their shares and average cost updated.")
        }

        if !missing.isEmpty {
          Section {
            ForEach(missing) { position in
              HStack {
                VStack(alignment: .leading, spacing: 2) {
                  Text(position.rawSymbol)
                    .font(.headline)
                  if !position.name.isEmpty {
                    Text(position.name)
                      .font(.caption)
                      .foregroundStyle(Palette.secondaryText)
                      .lineLimit(1)
                  }
                }
                Spacer()
                Text("Not found")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(Palette.loss)
              }
            }
          } header: {
            Text("Couldn't match")
          } footer: {
            Text("You can add these later with Add Stock.")
          }
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    .safeAreaInset(edge: .bottom) {
      Button(action: importSelected) {
        Text("Import \(included.count) \(included.count == 1 ? "Position" : "Positions")")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 8)
      }
      .buttonStyle(.dipwisePrimary)
      .disabled(included.isEmpty)
      .padding(.horizontal, 20)
      .padding(.vertical, 10)
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity)
      .background(Palette.canvas)
    }
  }

  // MARK: Actions

  private func read(_ url: URL) {
    let isScoped = url.startAccessingSecurityScopedResource()
    defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
    if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true, let data = try? Data(contentsOf: url) {
      readScreenshot(data)
      return
    }
    if UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true, let data = try? Data(contentsOf: url) {
      readPositions { try await StatementImport.positions(in: data) }
      return
    }
    guard let data = try? Data(contentsOf: url), let text = PortfolioImport.text(from: data) else {
      errorMessage = "Couldn't read this file. Make sure it's a CSV export."
      return
    }
    parse(text)
  }

  /// Reads the positions in a screenshot, then checks them like a file's.
  private func readScreenshot(_ data: Data) {
    readPositions { try await ScreenshotImport.positions(in: data) }
  }

  /// Reads positions with `reader` (a screenshot's or a PDF statement's), then checks them like a file's.
  private func readPositions(_ reader: @escaping () async throws -> [ImportedPosition]) {
    errorMessage = nil
    withAnimation(.smooth) { phase = .reading }
    Task {
      do {
        let found = try await reader()
        withAnimation(.smooth) { phase = .checking(count: found.count) }
        positions = await PortfolioImport.resolve(found)
        withAnimation(.smooth) { phase = .review }
      } catch {
        errorMessage = error.localizedDescription
        withAnimation(.smooth) { phase = .choose }
      }
    }
  }

  private func parse(_ text: String) {
    errorMessage = nil
    do {
      let parsed = try PortfolioImport.parse(text)
      withAnimation(.smooth) { phase = .checking(count: parsed.count) }
      Task {
        let resolved = await PortfolioImport.resolve(parsed)
        positions = resolved
        withAnimation(.smooth) { phase = .review }
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func importSelected() {
    let selected = included
    guard !selected.isEmpty else { return }
    for position in selected {
      guard let symbol = position.symbol else { continue }
      if let existing = holdings.first(where: { $0.symbol == symbol }) {
        existing.shares = position.shares
        if position.averageCost > 0 { existing.averageCost = position.averageCost }
        existing.splitsAppliedThrough = .now
        if let purchased = position.purchased { existing.addedAt = min(existing.addedAt, purchased) }
        // Dated buys become the individual purchases, so nothing has to be typed again.
        if !position.lots.isEmpty { existing.purchases = position.lots }
      } else {
        let holding = Holding(symbol: symbol, name: position.name.isEmpty ? symbol : position.name,
                              shares: position.shares, averageCost: position.averageCost)
        if let purchased = position.purchased { holding.addedAt = purchased }
        if !position.lots.isEmpty { holding.purchases = position.lots }
        // The broker's numbers already include every split so far.
        holding.splitsAppliedThrough = .now
        modelContext.insert(holding)
      }
    }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    ToastCenter.shared.show("Imported \(selected.count) \(selected.count == 1 ? "position" : "positions")", systemImage: "tray.and.arrow.down.fill")
    let symbols = selected.compactMap(\.symbol)
    Task { await quotes.refresh(symbols: symbols) }
    dismiss()
  }
}

/// One found position, tappable to include or leave out.
private struct ImportRow: View {
  @Binding var position: ImportedPosition
  var isUpdate: Bool

  var body: some View {
    Button {
      withAnimation(.snappy) { position.isIncluded.toggle() }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: position.isIncluded ? "checkmark.circle.fill" : "circle")
          .font(.title3)
          .foregroundStyle(position.isIncluded ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
        TickerBadge(symbol: position.symbol ?? position.rawSymbol, size: 38)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 6) {
            Text(position.symbol ?? position.rawSymbol)
              .font(.headline)
              .lineLimit(1)
            if isUpdate {
              Text("Update")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Palette.amberText)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Palette.amber.opacity(0.15), in: .capsule)
            }
          }
          if !position.name.isEmpty {
            Text(position.name)
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
              .lineLimit(1)
          }
        }
        .layoutPriority(1)
        Spacer(minLength: 8)
        VStack(alignment: .trailing, spacing: 2) {
          Text("\(position.shares.formatted(.number.precision(.fractionLength(0...4)))) sh")
            .font(.subheadline.weight(.semibold).monospacedDigit())
          if position.averageCost > 0 {
            Text("avg \(position.averageCost.formatted(.number.precision(.fractionLength(2))))")
              .font(.caption.monospacedDigit())
              .foregroundStyle(Palette.secondaryText)
          }
        }
        .lineLimit(1)
        .dipwiseScale(0.5)
        .fixedSize()
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(position.isIncluded ? .isSelected : [])
  }
}

/// Step-by-step export instructions for the common brokers.
private struct BrokerGuide: View {
  var body: some View {
    Form {
      Group {
        Section {
          ForEach(PortfolioImport.Broker.all) { broker in
            DisclosureGroup(broker.name) {
              Text(broker.steps)
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        } footer: {
          Text("Look for Export, Download or Statements in your broker's app or website, and choose CSV.")
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    .navigationTitle("Export from Your Broker")
  }
}

/// A sample file and what each column means.
private struct FileFormatGuide: View {
  var body: some View {
    Form {
      Group {
        Section {
          Text(ImportFormat.example)
            .font(.system(.footnote, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        } footer: {
          Text("One row per stock: its ticker, how many shares you own, and the average price you paid. A name and the date you first bought it are optional. Commas or semicolons both work.")
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    .navigationTitle("File Format")
  }
}

/// A prompt that turns a screenshot or list of positions into a file Owlfolio reads.
private struct AIPromptGuide: View {
  @State private var copied = false

  var body: some View {
    Form {
      Group {
        Section {
          Button(copied ? "Prompt Copied" : "Copy AI Prompt", systemImage: copied ? "checkmark" : "doc.on.doc") {
            copy()
          }
          .font(.headline)
          .sensoryFeedback(.success, trigger: copied) { _, new in new }
        } footer: {
          Text("Paste a screenshot or a list of your positions into ChatGPT, Claude or Gemini with this prompt, and save its answer as a .csv file.")
        }
        Section("Prompt") {
          Text(ImportFormat.aiPrompt)
            .font(.footnote)
            .foregroundStyle(Palette.secondaryText)
            .textSelection(.enabled)
            .padding(.vertical, 4)
        }
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    .navigationTitle("Let an AI Make It")
  }

  private func copy() {
    #if os(iOS)
    UIPasteboard.general.string = ImportFormat.aiPrompt
    #else
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(ImportFormat.aiPrompt, forType: .string)
    #endif
    withAnimation(.snappy) { copied = true }
    Task {
      try? await Task.sleep(for: .seconds(2))
      withAnimation(.snappy) { copied = false }
    }
  }
}
