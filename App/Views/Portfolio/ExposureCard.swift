import SwiftUI

/// The companies and countries behind the portfolio, with ETFs opened up. Each company shows how much of the money it
/// is, split into what's held directly and what comes through funds; a big hidden overlap gets a quiet warning.
struct ExposureCard: View {
  var exposure: Exposure
  @State private var showsAll = false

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
          Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.amber)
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
                if company.throughFunds > 0 { Capsule().fill(Palette.buy.opacity(0.4)).frame(width: max(3, company.throughFunds * unit)) }
              }
            }
            .frame(height: 8)
          }
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(company.name)
          .accessibilityValue(String(localized: "\(company.total.formatted(percent)) of your money: \(company.direct.formatted(percent)) directly, \(company.throughFunds.formatted(percent)) through your ETFs"))
        }
        HStack(spacing: 14) {
          legend(Palette.buy, "Held directly")
          legend(Palette.buy.opacity(0.4), "Through your ETFs")
          Spacer()
          if exposure.companies.count > 6 {
            Button(showsAll ? "Show Less" : "Show More") { withAnimation(.smooth) { showsAll.toggle() } }
              .font(.footnote.weight(.semibold))
              .frame(minHeight: 44)
              .contentShape(.rect)
          }
        }
      }

      if !exposure.countries.isEmpty {
        VStack(alignment: .leading, spacing: 8) {
          Text("Where your money is").font(.footnote.weight(.semibold)).foregroundStyle(Palette.secondaryText)
          FlowLayout(spacing: 6) {
            ForEach(exposure.countries.prefix(8)) { country in
              Text("\(country.name) \(country.weight.formatted(.percent.precision(.fractionLength(0))))")
                .font(.caption.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.quaternary.opacity(0.6), in: .capsule)
            }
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

  private func legend(_ color: Color, _ title: LocalizedStringKey) -> some View {
    HStack(spacing: 5) {
      Capsule().fill(color).frame(width: 14, height: 6)
      Text(title).font(.caption).foregroundStyle(Palette.secondaryText)
    }
  }
}
