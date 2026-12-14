import SwiftUI

/// A small "?" that opens a plain-language explanation from Dippy.
struct InfoButton: View {
  var topic: HelpTopic
  /// Smaller, for sitting beside a caption inside a card instead of beside a section title.
  var compact = false
  @Environment(\.isOnNavyCard) private var isOnNavyCard
  @Environment(\.colorScheme) private var colorScheme
  /// Navy from a navy card, and always in dark mode, so no sheet is ever white there.
  private var isNavy: Bool { isOnNavyCard || colorScheme == .dark }
  @State private var isPresented = false

  var body: some View {
    Button {
      isPresented = true
    } label: {
      Image(systemName: "questionmark.circle")
        .font(compact ? .caption : .subheadline)
        .foregroundStyle(Palette.buy)
        .frame(minWidth: compact ? 20 : 28, minHeight: compact ? 16 : 28)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("What is \(topic.title)?")
    // Exactly like every other sheet in the app: its surface, its X, its type, its light or dark.
    .dipwiseSheet(isPresented: $isPresented) {
      HelpSheet(topic: topic)
        .dipwiseMacSheet(width: 480, height: 600)
        .presentationDetents([.large])
        .dipwiseGrabber()
    }
  }
}

struct HelpSheet: View {
  var topic: HelpTopic
  /// Kept for older callers; the sheet now always follows the app's appearance, like every other sheet.
  var isNavy = false
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Group {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          HStack(alignment: .top, spacing: 14) {
            LivelyOwl(mood: .calm)
              .frame(width: 52, height: 60)
              .accessibilityHidden(true)
            Text(topic.body)
              .font(.body)
              .fixedSize(horizontal: false, vertical: true)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(18)
          .cardStyle()

          ForEach(topic.alertKinds) { kind in
            AlertKindExplanation(kind: kind)
              .padding(18)
              .frame(maxWidth: .infinity, alignment: .leading)
              .cardStyle()
          }

          if let example = topic.example {
            VStack(alignment: .leading, spacing: 6) {
              Label("For example", systemImage: "lightbulb.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.amberText)
              Text(example)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .cardStyle()
          }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 24)
      }
      .background(Palette.canvas)
      // Its own colors, never the presenting row's secondary gray, which sheets otherwise inherit.
      .foregroundStyle(Color.primary)
      .tint(Palette.buy)
      .navigationTitle(topic.title)
      #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
      #endif
      .dipwiseSheetClose { dismiss() }
      }
      .dipwiseSheetBars()
    }
  }

  /// The app's sheet surface, for sheets that draw their own background.
  static func background(isNavy: Bool) -> some View {
    Rectangle().fill(isNavy ? Brand.nightMiddle : Color(white: 0.97))
  }
}

/// One alert type: what it watches for, then how it works, both in full-strength text so nothing reads faded.
struct AlertKindExplanation: View {
  var kind: AlertKind

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        Image(systemName: kind.systemImage)
          .font(.body.weight(.bold))
          .foregroundStyle(.white)
          .frame(width: 38, height: 38)
          .background(kind.side.color, in: .rect(cornerRadius: 11, style: .continuous))
        Text(kind.title)
          .font(.headline)
        Spacer(minLength: 0)
      }
      Text(kind.explanation)
        .font(.body)
        .foregroundStyle(Color.primary)
        .fixedSize(horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 4) {
        Text("How it works")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.tint)
        Text(kind.howItWorks)
          .font(.subheadline)
          .foregroundStyle(Color.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
