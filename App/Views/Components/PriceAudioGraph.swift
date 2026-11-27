import Accessibility
import SwiftUI

/// A price line as an Audio Graph, so VoiceOver can play the chart as a rising and falling tone and read its
/// summary: the range of dates, the lowest and highest values, and the trend. With zones, it also says where the line
/// crossed into them, and each point says when it's inside one, so the zones can be heard, not only seen in color.
struct PriceAudioGraph: AXChartDescriptorRepresentable {
  struct Zone {
    var name: String
    var range: ClosedRange<Double>
  }

  var title: String
  var values: [Double]
  var dates: [Date]
  var zones: [Zone] = []
  var format: (Double) -> String

  func makeChartDescriptor() -> AXChartDescriptor {
    let count = min(values.count, dates.count)
    let spansOneDay = count > 1 && dates[count - 1].timeIntervalSince(dates[0]) < 2 * 86_400
    let dateLabel = { (date: Date) in
      spansOneDay ? date.formatted(date: .omitted, time: .shortened) : date.formatted(date: .abbreviated, time: .omitted)
    }
    let start = dates.first?.timeIntervalSince1970 ?? 0
    let end = max(start + 1, dates.prefix(count).last?.timeIntervalSince1970 ?? start + 1)
    let xAxis = AXNumericDataAxisDescriptor(title: String(localized: "Date"), range: start...end, gridlinePositions: []) { seconds in
      dateLabel(Date(timeIntervalSince1970: seconds))
    }
    let low = values.prefix(count).min() ?? 0
    let high = max(low + 0.0001, values.prefix(count).max() ?? 1)
    let yAxis = AXNumericDataAxisDescriptor(title: String(localized: "Price"), range: low...high, gridlinePositions: []) { format($0) }
    let points = (0..<count).map { index in
      let inside = zones.filter { $0.range.contains(values[index]) }.map(\.name)
      let label = inside.isEmpty ? dateLabel(dates[index]) : "\(dateLabel(dates[index])), \(inside.formatted(.list(type: .and)))"
      return AXDataPoint(x: dates[index].timeIntervalSince1970, y: values[index], label: label)
    }
    let series = AXDataSeriesDescriptor(name: title, isContinuous: true, dataPoints: points)
    return AXChartDescriptor(title: title, summary: summary, xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: [series])
  }

  /// "Up 4.2% from 182.10 to 189.75." The headline VoiceOver reads before the tones.
  private var summary: String {
    guard let first = values.first, let last = values.last, first > 0 else { return "" }
    let change = abs(last / first - 1).formatted(.percent.precision(.fractionLength(1)))
    let trend = last >= first
      ? String(localized: "Up \(change), from \(format(first)) to \(format(last)).")
      : String(localized: "Down \(change), from \(format(first)) to \(format(last)).")
    return ([trend] + zones.map(zoneSentence)).joined(separator: " ")
  }

  /// "Entered your buy zone 3 times, last on 12 Nov. Inside it now." or "Never reached your sell zone."
  private func zoneSentence(_ zone: Zone) -> String {
    let count = min(values.count, dates.count)
    var entries: [Int] = []
    for index in 0..<count where zone.range.contains(values[index]) && (index == 0 || !zone.range.contains(values[index - 1])) {
      entries.append(index)
    }
    guard let last = entries.last else { return String(localized: "Never reached \(zone.name).") }
    let when = dates[last].formatted(date: .abbreviated, time: .omitted)
    let now = zone.range.contains(values[count - 1]) ? " " + String(localized: "Inside it now.") : ""
    return String(localized: "Entered \(zone.name) \(entries.count) times, last on \(when).") + now
  }
}
