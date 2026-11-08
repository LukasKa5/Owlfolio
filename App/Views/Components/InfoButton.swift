import SwiftUI

/// A small "?" that opens a plain-language explanation from Dippy.
struct InfoButton: View {
  var topic: HelpTopic
  @Environment(\.isOnNavyCard) private var isOnNavyCard
  @Environment(\.colorScheme) private var colorScheme
  /// Navy from a navy card, and always in dark mode, so no sheet is ever white there.
  private var isNavy: Bool { isOnNavyCard || colorScheme == .dark }
  @State private var isPresented = false

  var body: some View {
    Button {
      isPresented = true
    } label: {
      Image(systemName: "questionmark.circle.fill")
        .font(.subheadline)
        .foregroundStyle(Palette.secondaryText)
        .frame(minWidth: 28, minHeight: 28)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("What is \(topic.title)?")
    .dipwiseSheet(isPresented: $isPresented) {
      HelpSheet(topic: topic, isNavy: isNavy)
        .dipwiseNavySheet(isNavy)
        .dipwiseMacClose { isPresented = false }
        .dipwiseMacSheet(width: 480, height: 600)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground { HelpSheet.background(isNavy: isNavy) }
    }
  }
}

struct HelpSheet: View {
  var topic: HelpTopic
  /// Navy when opened from a navy card or in dark mode, otherwise the app's light sheet.
  var isNavy = false
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          // Dippy and the question, centered like the top of an Apple sheet.
          VStack(spacing: 10) {
            LivelyOwl(mood: .calm)
              .frame(width: 66, height: 76)
              .accessibilityHidden(true)
            Text(topic.title)
              .font(.title2.bold())
              .multilineTextAlignment(.center)
          }
          .frame(maxWidth: .infinity)
          .padding(.top, 28)

          Text(topic.body)
            .font(.body)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)

          ForEach(topic.alertKinds) { kind in
            AlertKindExplanation(kind: kind)
              .padding(16)
              .background(cardFill, in: .rect(cornerRadius: 20, style: .continuous))
          }

          if let example = topic.example {
            VStack(alignment: .leading, spacing: 6) {
              Label("For example", systemImage: "lightbulb.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
              Text(example)
                .font(.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(cardFill, in: .rect(cornerRadius: 20, style: .continuous))
          }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 20)
      }
      Button {
        dismiss()
      } label: {
        Text("Got it")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 6)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(Palette.buy)
      .foregroundStyle(Brand.owlInk)
      .padding(.horizontal, 22)
      .padding(.bottom, 16)
    }
    .background(HelpSheet.background(isNavy: isNavy).ignoresSafeArea())
    .environment(\.isOnNavyCard, false)
    .environment(\.colorScheme, isNavy ? .dark : .light)
    .tint(isNavy ? Brand.mint : Palette.buy)
  }

  /// White, or, when opened from a navy card, exactly the card's own navy.
  static func background(isNavy: Bool) -> some View {
    Rectangle().fill(isNavy ? Brand.nightMiddle : Color(white: 0.97))
  }

  private var cardFill: AnyShapeStyle {
    isNavy ? AnyShapeStyle(Brand.nightTop) : AnyShapeStyle(Color.white)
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
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 4) {
        Text("How it works")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.tint)
        Text(kind.howItWorks)
          .font(.subheadline)
          .foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
