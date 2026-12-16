import Charts
import SwiftUI

struct Trends: View {
  @EnvironmentObject var book: BookModel
  let period: DateInterval
  @AppStorage("currency") var currency = Currency.TRY
  var body: some View {
    let rows = book.items.filter { period.contains($0.start ?? $0.created) }
    let lessons = rows.filter { $0.kind == .study || $0.kind == .lesson }
    let words = rows.filter { $0.kind == .word }
    let tests = rows.filter { Study.percentage($0["score"]) != nil }
    Section("Öğrenme") {
      if let value = Study.progress(lessons) {
        AppComponents.metric("Ders ilerlemesi", "%\(value)")
      }
      if !words.isEmpty {
        AppComponents.metric(
          "Kelime tekrarı",
          String(words.reduce(0) { $0 + (Int($1["hits"]) ?? 0) + (Int($1["misses"]) ?? 0) }))
      }
      if !tests.isEmpty {
        Text("Puanlar").font(.headline)
        Chart(tests) { x in
          if let score = Study.percentage(x["score"]) {
            PointMark(x: .value("Tarih", x.start ?? x.created), y: .value("Puan", score))
              .foregroundStyle(by: .value("Tür", x.kind.rawValue))
          }
        }.chartYScale(domain: 0...100).frame(height: 130)
      }
    }
    if book.isVisible(.finance) && !book.masked && book.snapshot.conflicts.isEmpty {
      let spending = rows.filter { e in
        e.kind == .movement && e.done && e.money?.currency == currency
          && e.start ?? .distantFuture <= Date()
          && [.income, .expense, .purchase, .refund].contains(e.money!.action)
      }
      if !spending.isEmpty {
        Section("Gelir ve harcama · " + currency.rawValue) {
          Chart(spending) { e in
            if let m = e.money, let d = e.start {
              BarMark(
                x: .value("Tarih", d, unit: period.duration > 86400 * 90 ? .month : .day),
                y: .value(
                  "Tutar",
                  NSDecimalNumber(decimal: m.action == .refund ? -m.amount : m.amount).doubleValue)
              )
              .foregroundStyle(by: .value("Tür", m.action == .income ? "Gelir" : "Gider"))
            }
          }.frame(height: 170)
        }
      }
    }
  }
}
