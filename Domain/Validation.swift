import Foundation

enum Study {
  static func percentage(_ text: String) -> Double? {
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
      .replacingOccurrences(of: ",", with: ".")
    guard let result = Double(value), (0...100).contains(result) else { return nil }
    return result
  }

  static func validate(_ e: Entry) throws {
    if e.kind == .listening,
      ["correct", "wrong", "blank", "total"].contains(where: { !e[$0].isEmpty }),
      accuracy(e) == nil
    {
      throw Problem("Doğru, yanlış ve boş sayılarının toplamı soru sayısına eşit olmalı.")
    }
    if e.kind == .writing {
      if !e["wordGoal"].isEmpty, !(1...100_000).contains(Int(e["wordGoal"]) ?? 0) {
        throw Problem("Kelime hedefi için 1 ile 100.000 arasında bir tam sayı yazın.")
      }
      if !e["timeGoal"].isEmpty, !(1...1440).contains(Int(e["timeGoal"]) ?? 0) {
        throw Problem("Yazma süresi için 1 ile 1.440 dakika arasında bir tam sayı yazın.")
      }
    }
    if !e["score"].isEmpty, percentage(e["score"]) == nil {
      throw Problem("Puan 0 ile 100 arasında olmalı.")
    }
    if [.exam, .subject, .assignment, .project].contains(e.kind) {
      for key in ["grade", "weight"] where !e[key].isEmpty {
        guard percentage(e[key]) != nil else {
          throw Problem("Not ve not ağırlığı 0 ile 100 arasında olmalı.")
        }
      }
    }
  }
}
enum Ledger {
  static func validate(_ e: Entry) throws {
    guard let m = e.money else { throw Problem("Finans bilgileri eksik.") }
    var a = m.amount
    var rounded = Decimal()
    NSDecimalRound(&rounded, &a, m.currency.scale, .plain)
    guard !a.isNaN, abs(a) < Decimal(1_000_000_000_000_000), e.kind == .rate || a == rounded,
      e.kind == .account || m.action == .adjust && e.kind == .movement && a != 0 || a > 0
    else { throw Problem("Tutarı ve para biriminin ondalık hassasiyetini denetleyin.") }
    if e.kind == .rate
      && (e["provider"].isEmpty || e.start == nil || Currency(rawValue: e["quote"]) == nil)
    {
      throw Problem("Kur kaynağı, tarih ve karşı para birimi gerekli.")
    }
    if e.kind == .movement && e.rule != nil && e.done {
      throw Problem("Tekrarlı işlemi planlandı durumunda tutun. Ödemeleri tek tek onaylayın.")
    }
    if e.kind == .movement
      && (m.account == nil || e.start == nil
        || m.action.paired && (m.other == nil || m.other == m.account))
    {
      throw Problem("Tarih ve ilgili hesapları seçin.")
    }
  }
}
