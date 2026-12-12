import SwiftUI
import WidgetKit

@main
struct DipwiseWidgets: WidgetBundle {
  var body: some Widget {
    PortfolioWidget()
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

