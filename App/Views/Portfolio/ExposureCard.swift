import SwiftUI

/// The companies behind the portfolio (their countries are in Allocation), with ETFs opened up. Each company shows how much of the money it
/// is, split into what's held directly and what comes through funds; a big hidden overlap gets a quiet warning.
struct ExposureCard: View {
  var exposure: Exposure
  @State private var showsAll = false
  /// The company under the pointer, or the last one touched: its bar shows how much is direct and how much through ETFs.
  @State private var focused: String?

  private var percent: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)) }
  private var companies: [Exposure.Company] { Array(exposure.companies.prefix(showsAll ? 15 : 6)) }
  private var largest: Double { exposure.companies.first?.total ?? 1 }

  /// One company that's a big part of the money mostly through funds, which people rarely notice.
  private var overlap: Exposure.Company? {
    exposure.companies.first { $0.total >= 0.05 && $0.throughFunds >= $0.direct && $0.throughFunds >= 0.02 }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      if let overlap {
        Label {
          Text("\(overlap.name) is \(overlap.total.formatted(percent)) of your money, \(overlap.throughFunds.formatted(percent)) of it through your ETFs.")
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
          Image(systemName: "lightbulb.fill").foregroundStyle(Palette.amber)
        }
        .font(.subheadline.weight(.semibold))
      }

      VStack(alignment: .leading, spacing: 12) {
        ForEach(companies) { company in
          VStack(alignment: .leading, spacing: 5) {
            HStack {
              Text(company.name.companyShortName).font(.subheadline.weight(.semibold)).lineLimit(1)
              Spacer(minLength: 8)
              Text(company.total.formatted(percent)).font(.subheadline.weight(.bold).monospacedDigit())
            }
            GeometryReader { geometry in
              let unit = geometry.size.width / max(largest, 0.0001)
              HStack(spacing: 2) {
                if company.direct > 0 { Capsule().fill(Palette.buy).frame(width: max(3, company.direct * unit)) }
                if company.throughFunds > 0 { Capsule().fill(Palette.throughFunds).frame(width: max(3, company.throughFunds * unit)) }
              }
            }
            .frame(height: 8)
            // Like the other breakdowns: pointing at a bar (or touching it on iPhone) shows each part's share.
            if focused == company.id {
              HStack(spacing: 12) {
                if company.direct > 0 { part(Palette.buy, company.direct, "direct") }
                if company.throughFunds > 0 { part(Palette.throughFunds, company.throughFunds, "through ETFs") }
              }
              .transition(.opacity.combined(with: .move(edge: .top)))
            }
          }
          .contentShape(.rect)
          .onHover { inside in
            withAnimation(.snappy(duration: 0.18)) {
              if inside { focused = company.id } else if focused == company.id { focused = nil }
            }
          }
          #if os(iOS)
          .onTapGesture { withAnimation(.snappy(duration: 0.2)) { focused = focused == company.id ? nil : company.id } }
          #endif
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(company.name)
          .accessibilityValue(String(localized: "\(company.total.formatted(percent)) of your money: \(company.direct.formatted(percent)) directly, \(company.throughFunds.formatted(percent)) through your ETFs"))
        }
        HStack(spacing: 14) {
          legend(Palette.buy, "Held directly")
          legend(Palette.throughFunds, "Through your ETFs")
          Spacer()
          if exposure.companies.count > 6 {
            Button(showsAll ? "Show Less" : "Show All") { withAnimation(.smooth) { showsAll.toggle() } }
              .font(.footnote.weight(.semibold))
              .frame(minHeight: 44)
              .contentShape(.rect)
          }
        }
      }

      if !exposure.twins.isEmpty {
        Text("European ETFs are opened up through the US ETF that tracks the same index: \(exposure.twins.map { "\($0.symbol) → \($0.basedOn)" }.joined(separator: ", ")). Holdings from the latest fund filings.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(18)
    .cardStyle()
  }

  private func part(_ color: Color, _ share: Double, _ title: LocalizedStringKey) -> some View {
    HStack(spacing: 5) {
      Circle().fill(color).frame(width: 7, height: 7)
      Text(share.formatted(percent)).fontWeight(.semibold).monospacedDigit()
      Text(title).foregroundStyle(Palette.secondaryText)
    }
    .font(.caption)
  }

  private func legend(_ color: Color, _ title: LocalizedStringKey) -> some View {
    HStack(spacing: 5) {
      Capsule().fill(color).frame(width: 14, height: 6)
      Text(title).font(.caption).foregroundStyle(Palette.secondaryText)
    }
  }
}
