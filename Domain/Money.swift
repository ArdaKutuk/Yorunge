import Foundation

enum Currency: String, CaseIterable, Codable {
  case TRY, EUR, USD, GBP, CHF, CAD, AUD, SEK, NOK, DKK, PLN, JPY
  var scale: Int { self == .JPY ? 0 : 2 }
  func format(_ amount: Decimal) -> String {
    amount.formatted(.currency(code: rawValue).locale(Locale(identifier: "tr_TR")))
  }
}
enum AccountType: String, Codable, CaseIterable {
  case checking = "Vadesiz"
  case cash = "Nakit"
  case saving = "Tasarruf"
  case foreign = "Döviz"
  case card = "Kredi kartı"
  case debt = "Borç"
  case asset = "Varlık"
  case due = "Alacak"
  var liquid: Bool { [.checking, .cash, .saving, .foreign].contains(self) }
  var liability: Bool { self == .card || self == .debt }
}
enum Action: String, Codable, CaseIterable {
  case income = "Gelir"
  case expense = "Gider"
  case transfer = "Transfer"
  case purchase = "Kart harcaması"
  case repay = "Kart ödemesi"
  case debt = "Borç ödemesi"
  case loan = "Kredi alımı"
  case lend = "Verilen borç"
  case collect = "Tahsilat"
  case refund = "İade"
  case adjust = "Düzeltme"
  case save = "Birikim katkısı"
  case withdraw = "Birikim çekimi"
  var paired: Bool { ![.income, .expense, .purchase, .refund, .adjust].contains(self) }
}
struct Money: Codable, Equatable {
  var currency: Currency = .TRY
  var type: AccountType = .checking
  var action: Action = .expense
  var amount: Decimal = 0
  var limit: Decimal = 0
  var minimum: Decimal = 0
  var account: UUID?
  var other: UUID?
  var goal: UUID?
  var included = true
  var archived = false
}
