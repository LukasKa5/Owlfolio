import SwiftUI
import WidgetKit

@main
struct DipwiseWidgets: WidgetBundle {
  /// Prices in the user's own currency, with the rates the iPhone app saved.
  init() {
    Quote.displayConversion.loadShared()
  }

  var body: some Widget {
    PortfolioWidget()
    WeekWidget()
    PlansWidget()
    StockPlanWidget()
    OddsWidget()
    FlockMoodWidget()
    FlockZonesWidget()
    OpenPlansControl()
    #if os(iOS)
    ZoneLiveActivity()
    PortfolioLiveActivity()
    #endif
  }
}

