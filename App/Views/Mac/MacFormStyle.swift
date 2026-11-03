#if os(macOS)
import SwiftUI

/// Forms on the Mac drawn like the app's cards: white rows on the canvas in light mode, navy on black in dark mode.
/// The system's grouped style paints its own rows and ignores row backgrounds.
struct DipwiseMacFormStyle: FormStyle {
  func makeBody(configuration: Configuration) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        ForEach(sections: configuration.content) { section in
          VStack(alignment: .leading, spacing: 8) {
            section.header
              .font(.headline)
              .padding(.horizontal, 4)
            let rows = section.content
            // A section of rows marked bare, like the Pro card, brings its own look.
            if !rows.isEmpty && rows.allSatisfy(\.containerValues.isBareFormRow) {
              ForEach(subviews: rows) { $0 }
            } else {
              VStack(spacing: 0) {
                ForEach(subviews: rows) { row in
                  row
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                  if row.id != rows.last?.id {
                    Divider().padding(.leading, 14)
                  }
                }
              }
              .background(Palette.card, in: .rect(cornerRadius: 16, style: .continuous))
            }
            section.footer
              .font(.footnote)
              .foregroundStyle(Palette.secondaryText)
              .padding(.horizontal, 4)
          }
        }
      }
      .padding(20)
      .frame(maxWidth: 680)
      .frame(maxWidth: .infinity)
    }
    // In a sheet the title and button bars belong to the form's navigation, so they take the same color here.
    .toolbarBackground(Palette.canvas, for: .automatic)
    .toolbarBackgroundVisibility(.visible, for: .automatic)
    .buttonStyle(.plain)
    .toggleStyle(MacRowToggleStyle())
    .labeledContentStyle(MacRowLabeledStyle())
  }
}

extension FormStyle where Self == DipwiseMacFormStyle {
  static var dipwise: DipwiseMacFormStyle { DipwiseMacFormStyle() }
}

private struct MacRowToggleStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack {
      configuration.label
      Spacer(minLength: 12)
      Toggle("", isOn: configuration.$isOn)
        .toggleStyle(.switch)
        .labelsHidden()
    }
  }
}

private struct MacRowLabeledStyle: LabeledContentStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack {
      configuration.label
      Spacer(minLength: 12)
      configuration.content
        .frame(maxWidth: 200, alignment: .trailing)
    }
  }
}
#endif
