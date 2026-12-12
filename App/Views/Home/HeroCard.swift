import SwiftUI

/// The "night watch" card at the top of Home. Scrub the chart to read past values; tap the header for details.
struct HeroCard: View {
  var title: String
  var value: String
  var change: Double?
  var changeCaption: String
  var values: [Double]
  var dates: [Date]
  var stats: [HeroStat]
  var format: (Double) -> String
  @Binding var period: ChartPeriod
  var earliest: Date
  var openDetails: (() -> Void)?
  var mood: OwlMood = .calm
  var status: DippyStatus?

  @State private var selectedIndex: Int?
  @AppStorage(DippyOutfit.storageKey, store: AppGroup.defaults) private var outfit = DippyOutfit.none.rawValue
  @Environment(SubscriptionManager.self) private var subscription
  /// Winter mode: how much snow has settled on the line since the card appeared.

  private var isWinter: Bool { WinterMode.isOn(outfit: outfit, isPro: subscription.isPro) }
  @ScaledMetric(relativeTo: .largeTitle) private var valueSize = 40.0

  private var isIntraday: Bool {
    guard let first = dates.first, let last = dates.last else { return false }
    return last.timeIntervalSince(first) < 2 * 86_400
  }

  private var selection: (value: Double, date: Date?)? {
    guard let selectedIndex, values.indices.contains(selectedIndex) else { return nil }
    return (values[selectedIndex], dates.indices.contains(selectedIndex) ? dates[selectedIndex] : nil)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      header

      if values.count > 1 {
        // On one day the line takes the color of the day's change, so a day that's up never draws red because it
        // opened higher than it closed.
        InteractiveChart(values: values, dates: dates, lineColor: isIntraday ? change.map { $0 >= 0 ? Palette.gain : Palette.loss } : nil,
                         owlMood: mood, isSnowing: isWinter, selectedIndex: $selectedIndex)
          .frame(height: 190)
          .overlay(alignment: .top) {
            if isWinter { SantaFlyover().frame(height: 60).clipped() }
          }
      } else {
        HStack {
          Spacer()
          LivelyOwl().frame(height: 110)
          Spacer()
        }
        .padding(.vertical, 20)
      }

      if let status {
        Button {
          if status.canWake { OwlWake.shared.wake() }
        } label: {
          Label(status.text, systemImage: status.systemImage)
            .font(.footnote.weight(.semibold))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentTransition(.opacity)
        }
        .buttonStyle(.plain)
        // Not disabled: a disabled button dims its text, and this line has to stay readable.
        .allowsHitTesting(status.canWake)
        .accessibilityRemoveTraits(status.canWake ? [] : .isButton)
        .accessibilityHint(status.canWake ? "Wakes Dippy" : "")
        .animation(.smooth, value: status)
      }

      PeriodPicker(period: $period, presets: [.day, .week, .month, .threeMonths, .year, .fiveYears], earliest: earliest)

      // Beyond today the line is today's shares priced back in time, not a record of past buys, so it says so.
      if !isIntraday && values.count > 1 {
        Text("Your positions today, valued over time")
          .font(.caption)
          .foregroundStyle(.white.opacity(0.7))
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.top, -6)
      }

      // Three tiles side by side when their numbers fit at full size; on narrow screens, like iPhone Duo's outer
      // display, or at large text sizes, rows instead, so no number is ever shrunk to fit.
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 10) {
          ForEach(stats) { stat in
            HeroStatTile(stat: stat)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        VStack(spacing: 0) {
          ForEach(stats) { stat in
            HeroStatRow(stat: stat)
            if stat.id != stats.last?.id {
              Divider().overlay(.white.opacity(0.08)).padding(.leading, 44)
            }
          }
        }
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
      }
      .contentShape(.rect)
      .onTapGesture { openDetails?() }
    }
    .padding(20)
    .winterHeroScene(isWinter)
    .heroCardStyle()
  }

  private var header: some View {
    Button {
      openDetails?()
    } label: {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 6) {
          if let selection {
            Text(selection.date.map { isIntraday ? $0.formatted(date: .omitted, time: .shortened) : $0.formatted(date: .abbreviated, time: .omitted) } ?? "")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(.primary)
            Text(format(selection.value))
              .font(.system(size: valueSize, weight: .bold, design: .rounded))
              .monospacedDigit()
              .dipwiseScale(0.5)
              .lineLimit(1)
            if let last = values.last, selection.value > 0 {
              ChangeBadge(change: last / selection.value - 1, caption: "since then", positiveColor: Palette.gain, negativeColor: Palette.loss)
            }
          } else {
            Text(title)
              .font(.subheadline.weight(.semibold))
            Text(value)
              .font(.system(size: valueSize, weight: .bold, design: .rounded))
              .monospacedDigit()
              .dipwiseScale(0.5)
              .lineLimit(1)
              .contentTransition(.numericText())
            if let change {
              ChangeBadge(change: change, caption: changeCaption, positiveColor: Palette.gain, negativeColor: Palette.loss)
            }
          }
        }
        Spacer()
        if openDetails != nil {
          DisclosureChevron()
            .padding(.top, 4)
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .allowsHitTesting(openDetails != nil)
    .accessibilityHint(openDetails == nil ? "" : "Opens portfolio details")
  }
}

/// Equal when everything it shows is equal, so Home's redraws skip the chart when nothing in it changed. The actions
/// aren't compared: they do the same thing every time.
extension HeroCard: Equatable {
  static func == (lhs: HeroCard, rhs: HeroCard) -> Bool {
    lhs.title == rhs.title && lhs.value == rhs.value && lhs.change == rhs.change && lhs.changeCaption == rhs.changeCaption
      && lhs.values == rhs.values && lhs.dates == rhs.dates && lhs.stats == rhs.stats && lhs.period == rhs.period
      && lhs.earliest == rhs.earliest && lhs.mood == rhs.mood && lhs.status == rhs.status
  }
}

struct HeroStat: Identifiable, Equatable {
  var value: String
  var label: String
  var systemImage: String
  var tint: Color

  var id: String { label }
}

struct HeroStatTile: View {
  var stat: HeroStat

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Image(systemName: stat.systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(stat.tint)
        .frame(height: 20)
      Text(stat.value)
        .font(.title3.bold())
        .lineLimit(1)
        .fixedSize()
        .contentTransition(.numericText())
      Text(LocalizedStringKey(stat.label))
        .font(.caption.weight(.semibold))
        .lineLimit(1)
        .fixedSize()
    }
    .frame(maxWidth: .infinity, minHeight: 74, maxHeight: .infinity, alignment: .topLeading)
    .padding(14)
    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
    .accessibilityElement(children: .combine)
  }
}

/// A hero number as a row, for when three tiles side by side would have to shrink their numbers.
struct HeroStatRow: View {
  var stat: HeroStat

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: stat.systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(stat.tint)
        .frame(width: 20)
      Text(LocalizedStringKey(stat.label))
        .font(.subheadline.weight(.semibold))
      Spacer(minLength: 8)
      Text(stat.value)
        .font(.headline.monospacedDigit())
        .multilineTextAlignment(.trailing)
        .contentTransition(.numericText())
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 12)
    .accessibilityElement(children: .combine)
  }
}
