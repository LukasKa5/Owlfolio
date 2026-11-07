import SwiftUI

/// Every question Siri can answer from Dipwise, with the exact words to say.
struct SiriPhrasesView: View {
  private let groups: [(symbol: String, title: LocalizedStringKey, phrases: [LocalizedStringKey], answer: LocalizedStringKey)] = [
    ("chart.line.uptrend.xyaxis", "Your portfolio", ["“How's my portfolio in Dipwise?”", "“My portfolio today in Dipwise”"],
     "Your portfolio's value and today's change."),
    ("scope", "Your closest plan", ["“What's closest to my zone in Dipwise?”", "“Check my plans in Dipwise”"],
     "Which stock is nearest its buy or sell zone, and how far it has to go."),
    ("arrow.up.arrow.down", "Today's biggest move", ["“What's moving in Dipwise?”", "“Biggest mover in Dipwise”"],
     "The stock you follow that moved most today."),
    ("calendar", "Dividends", ["“Who pays me next in Dipwise?”", "“Next dividend in Dipwise”"],
     "Which of your stocks pays a dividend next, about how much, and when."),
    ("person.3.fill", "The Flock", ["“How does the flock feel in Dipwise?”", "“Flock mood in Dipwise”"],
     "How bullish Dipwise investors are this week."),
  ]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        HStack(spacing: 12) {
          LivelyOwl(mood: .calm).frame(width: 52, height: 60)
          Text("Say “Hey Siri” or hold the side button, then one of these. Dippy answers without opening the app.")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
        ForEach(groups.indices, id: \.self) { index in
          let group = groups[index]
          VStack(alignment: .leading, spacing: 8) {
            Label(group.title, systemImage: group.symbol)
              .font(.headline)
              .foregroundStyle(Palette.buy)
            ForEach(group.phrases.indices, id: \.self) { phrase in
              Text(group.phrases[phrase])
                .font(.body.weight(.medium))
            }
            Text(group.answer)
              .font(.footnote)
              .foregroundStyle(Palette.secondaryText)
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(16)
          .frame(maxWidth: .infinity, alignment: .leading)
          .cardStyle()
        }
      }
      .padding(20)
      .frame(maxWidth: 700)
      .frame(maxWidth: .infinity)
    }
    .background(Palette.canvas)
    .navigationTitle("What to Say to Siri")
    .navigationBarTitleDisplayMode(.inline)
  }
}
