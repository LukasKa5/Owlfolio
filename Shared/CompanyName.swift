import Foundation

extension String {
  /// A company's everyday name, without its legal form: "NVIDIA Corporation" is "NVIDIA", "Amazon.com, Inc." is
  /// "Amazon.com", "Siemens Aktiengesellschaft" is "Siemens". Used in compact rows, so names fit instead of ending
  /// in "…". Funds keep their full names, which carry meaning ("Vanguard S&P 500 ETF").
  var companyShortName: String {
    let suffixes = [
      " Aktiengesellschaft", " Corporation", " Incorporated", " Holdings", " Holding", " Company", " Limited", " Group",
      " & Co. KGaA", " KGaA", " Corp.", " Corp", ", Inc.", " Inc.", " Inc", " Co.", " plc", " PLC", " N.V.", " S.A.", " SE",
      " AG", " Ltd.", " Ltd", " Class A", " Class B", " Class C",
    ]
    var name = trimmingCharacters(in: .whitespaces)
    guard !name.localizedCaseInsensitiveContains("ETF"), !name.localizedCaseInsensitiveContains("Fund") else { return name }
    var changed = true
    while changed {
      changed = false
      for suffix in suffixes where name.hasSuffix(suffix) && name.count > suffix.count + 1 {
        name = String(name.dropLast(suffix.count)).trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        changed = true
      }
    }
    return name.isEmpty ? self : name
  }
}
