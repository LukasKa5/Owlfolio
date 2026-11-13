import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center and Lock Screen button that opens straight on the user's plans.
struct OpenPlansControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "app.bitrig.lukaskaniansky.dipwise.open-plans") {
      ControlWidgetButton(action: OpenPlansIntent()) {
        Label("Your Plans", systemImage: "binoculars.fill")
      }
    }
    .displayName("Your Plans")
    .description("Open your plans in Owlfolio.")
  }
}

struct OpenPlansIntent: AppIntent {
  static let title: LocalizedStringResource = "Open Your Plans"
  static let openAppWhenRun = true

  func perform() async throws -> some IntentResult { .result() }
}
