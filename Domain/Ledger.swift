import Foundation

enum Integrity {
  static func check(_ current: Snapshot, _ edits: [Entry], _ purge: Set<UUID>) throws {
    var rows = current.rows
    for id in purge { rows[id] = nil }
    for e in edits {
      try e.validate()
      rows[e.id] = e
    }
    for e in rows.values {
      if let parent = e.parent, purge.contains(parent) {
        throw Problem("Önce bağlı kayıtları kaldırın veya bağlantıyı değiştirin.")
      }
      if e.kind.finance, let m = e.money {
        for id in [m.account, m.other, m.goal].compactMap({ $0 })
        where purge.contains(id) || (e.deleted == nil && rows[id]?.deleted != nil) {
          throw Problem("Bağlı finans kaydı var. Önce ilişkili işlemi düzenleyin.")
        }
        if e.deleted == nil && e.kind == .statement, let id = m.account,
          let edited = edits.first(where: { $0.id == id }), let prior = current.rows[id]?.money,
          prior.type == .card
            && (edited.money?.type != .card || edited.money?.currency != prior.currency)
        {
          throw Problem("Kartın bağlı ekstresi var. Önce ekstre bağlantısını düzenleyin.")
        }
        if e.deleted == nil && e.kind == .movement {
          try Ledger.links(m, rows)
          if let id = m.goal, rows[id]?.kind != .goal || rows[id]?.money?.currency != m.currency {
            throw Problem("Birikim hedefinin para birimini denetleyin.")
          }
          if let id = e.parent, rows[id]?.kind == .movement {
            guard let purchase = rows[id], purchase.deleted == nil, purchase.status != .cancelled
            else { throw Problem("Önce bağlı taksit kayıtlarını düzenleyin veya çöpe taşıyın.") }
            if let old = current.rows[id], old.money != purchase.money {
              throw Problem(
                "Taksitlerin bağlı olduğu tutar değiştirilemez. Önce taksitleri kaldırın.")
            }
          }
        }
      }
    }
    for e in edits where e.deleted == nil {
      if e.kind.finance { try Ledger.checkBank(e, rows: rows) }
      var seen: Set<UUID> = [e.id]
      var next = e.parent
      while let id = next {
        guard seen.insert(id).inserted, let parent = rows[id] else {
          throw Problem("Geçersiz veya döngüsel kayıt bağlantısı.")
        }
        next = parent.parent
      }
    }
  }
}
extension Ledger {
  static func links(_ m: Money, _ rows: [UUID: Entry]) throws {
    func type(_ id: UUID?) throws -> AccountType {
      guard let id, let a = rows[id], a.kind == .account, a.deleted == nil, let info = a.money,
        info.currency == m.currency
      else { throw Problem("Etkin ve aynı para biriminde hesap seçin.") }
      return info.type
    }
    let a = try type(m.account)
    let b = m.action.paired ? try type(m.other) : nil
    let ok: Bool
    switch m.action {
    case .adjust: ok = true
    case .refund: ok = a.liquid || a == .card
    case .purchase: ok = a == .card
    case .repay: ok = a.liquid && b == .card
    case .loan, .debt: ok = a.liquid && b == .debt
    case .lend, .collect: ok = a.liquid && b == .due
    case .transfer, .save, .withdraw: ok = a.liquid && b?.liquid == true
    default: ok = a.liquid
    }
    guard ok else {
      throw Problem(
        "İşlem türüne uygun hesap seçin. Ödeme için ilk hesap nakit, ikinci hesap borç veya kart olmalı."
      )
    }
  }
  static func installments(_ amount: Decimal, _ count: Int, _ currency: Currency) throws
    -> [Decimal]
  {
    guard (1...600).contains(count), amount > 0, amount < Decimal(1_000_000_000_000_000) else {
      throw Problem("Taksit bilgisi geçersiz.")
    }
    let factor: Decimal = currency == .JPY ? 1 : 100
    let units = NSDecimalNumber(decimal: amount * factor).intValue
    guard Decimal(units) == amount * factor, units >= count else {
      throw Problem("Kuruş hassasiyeti veya taksit sayısı geçersiz.")
    }
    return (0..<count).map { Decimal(units / count + ($0 < units % count ? 1 : 0)) / factor }
  }
}
struct Forecast: Identifiable {
  let entry: Entry
  let change: Decimal
  let balance: Decimal
  var id: UUID { entry.id }
}
struct Balance {
  var balances = [UUID: Decimal]()
  var accounts = [UUID: Money]()
  var income: Decimal = 0, spent: Decimal = 0, today: Decimal = 0, flow: Decimal = 0
  var allocations = [UUID: Decimal]()
  var forecast = [Forecast]()
  var cash: Decimal { sum { $0.liquid } }
  var debt: Decimal { sum { $0.liability } }
  var assets: Decimal { sum { !$0.liability } }
  var receivable: Decimal { sum { $0 == .due } }
  var expected: Decimal { forecast.reduce(0) { $0 + max(0, $1.change) } }
  var outgoing: Decimal { forecast.reduce(0) { $0 + max(0, -$1.change) } }
  func sum(_ matches: (AccountType) -> Bool) -> Decimal {
    accounts.reduce(0) {
      $0 + ($1.value.included && matches($1.value.type) ? balances[$1.key, default: 0] : 0)
    }
  }
  init(
    _ records: [Entry], _ currency: Currency, now: Date = Date(), through: Date,
    calendar c: Calendar = .book
  ) {
    var seen = Set<UUID>()
    let rows = records.filter {
      $0.deleted == nil && $0.money?.currency == currency && seen.insert($0.id).inserted
    }
    for e in rows where e.kind == .account {
      accounts[e.id] = e.money
      balances[e.id] = (e.start ?? .distantPast) <= now ? e.money?.amount : 0
    }
    let moves = rows.filter {
      $0.kind == .movement && $0.status != .cancelled && $0.status != .skipped
    }
    let first = moves.compactMap(\.start).min() ?? now
    let all = Schedule.expand(moves, first, max(now, through).addingTimeInterval(1))
    var pending = [Entry]()
    for x in all {
      guard let m = x.money, let id = m.account, let a = accounts[id], let date = x.start else {
        continue
      }
      guard x.done && date <= now else {
        if date <= through { pending.append(x) }
        continue
      }
      let before = cash
      var cost: Decimal = 0
      var revenue: Decimal = 0
      let v = m.amount
      func second(_ delta: Decimal) {
        if let target = m.other { balances[target, default: 0] += delta }
      }
      switch m.action {
      case .income:
        balances[id, default: 0] += v
        revenue = v
      case .expense:
        balances[id, default: 0] -= v
        cost = v
      case .transfer, .save, .withdraw:
        balances[id, default: 0] -= v
        second(v)
        if let goal = m.goal { allocations[goal, default: 0] += m.action == .withdraw ? -v : v }
      case .purchase:
        balances[id, default: 0] += v
        cost = v
      case .repay, .debt:
        balances[id, default: 0] -= v
        second(-v)
      case .loan:
        balances[id, default: 0] += v
        second(v)
      case .lend:
        balances[id, default: 0] -= v
        second(v)
      case .collect:
        balances[id, default: 0] += v
        second(-v)
      case .refund:
        balances[id, default: 0] += a.type.liability ? -v : v
        cost = -v
      case .adjust: balances[id, default: 0] += v
      }
      if c.isDate(date, equalTo: now, toGranularity: .month) {
        income += revenue
        spent += cost
        flow += cash - before
      }
      if c.isDate(date, inSameDayAs: now) { today += cost }
    }
    var projected = cash
    for x in pending {
      guard let m = x.money, let id = m.account, let account = accounts[id], account.included,
        account.type.liquid
      else { continue }
      let delta: Decimal
      switch m.action {
      case .income, .loan, .collect, .refund, .adjust: delta = m.amount
      case .expense, .repay, .debt, .lend: delta = -m.amount
      default: continue
      }
      projected += delta
      forecast.append(Forecast(entry: x, change: delta, balance: projected))
    }
  }
}

extension Ledger {
  static func purchasePlan(_ entry: Entry) throws -> [Entry] {
    guard let m = entry.money, m.action == .purchase, !entry["parts"].isEmpty, entry.revision == 0
    else { return [entry] }
    guard let date = entry.deadline, let account = m.other, let count = Int(entry["parts"]),
      entry.rule == nil
    else {
      throw Problem("İlk ödeme tarihi, taksit sayısı ve ödeme hesabı gerekli. Tekrarı kapatın.")
    }
    let parts = try installments(m.amount, count, m.currency)
    var result = [entry]
    for (i, amount) in parts.enumerated() {
      let step = entry["cadence"] == "fortnight" ? 14 : entry["cadence"] == "week" ? 7 : 0
      guard
        let due = Calendar.book.date(
          byAdding: step == 0 ? .month : .day, value: step == 0 ? i : step * i, to: date)
      else {
        throw Problem("Taksit tarihi geçersiz.")
      }
      let id = UUID.stable(entry.id.uuidString + "-" + String(i))
      let money = Money(
        currency: m.currency, action: .repay, amount: amount, account: account, other: m.account)
      result.append(
        Entry(
          id: id, kind: .movement, title: entry.title + " · \(i+1)/\(count)", parent: entry.id,
          start: due, money: money))
    }
    return result
  }
}

// Türkiye Bankalar Birliği, Eylül 2026, mevduat bankaları şube sayıları.
enum BankCatalog {
  static let names = [
    "Ziraat Bankası", "Halkbank", "İş Bankası", "VakıfBank", "Garanti BBVA", "Yapı Kredi", "Akbank",
    "DenizBank", "TEB", "QNB",
  ]
  static let networks = ["TROY", "Visa", "Mastercard", "American Express", "Diğer"]
  static func nextDay(_ number: Int, from date: Date, calendar c: Calendar = .book) -> Date? {
    guard (1...31).contains(number), let month = c.dateInterval(of: .month, for: date) else {
      return nil
    }
    for first in [month.start, month.end] {
      let days = c.range(of: .day, in: .month, for: first)?.count ?? 28
      let day = c.day(first, min(number, days) - 1)
      if day >= c.day(date) { return day }
    }
    return nil
  }
}
extension Entry {
  var bankName: String { self["institution"].isEmpty ? "Diğer hesaplar" : self["institution"] }
  var accountLabel: String { self["institution"].isEmpty ? title : bankName + " · " + title }
  var cardLabel: String {
    let kind = money?.type == .card ? "Kredi kartı" : "Banka kartı"
    return [kind, self["network"], self["last4"].isEmpty ? "" : "•••• " + self["last4"]].filter {
      !$0.isEmpty
    }.joined(separator: " · ")
  }
}
extension Ledger {
  static func checkBank(_ e: Entry, rows: [UUID: Entry]) throws {
    guard let m = e.money else { return }
    if e.kind == .account {
      let digits = e["last4"]
      guard digits.isEmpty || (digits.count == 4 && digits.allSatisfy { $0.isASCII && $0.isNumber })
      else {
        throw Problem("Kartın yalnızca son dört hanesini girin.")
      }
      for key in ["cutDay", "dueDay"] where !e[key].isEmpty {
        guard let day = Int(e[key]), (1...31).contains(day) else {
          throw Problem("Ayın 1 ile 31 arasında bir gününü seçin.")
        }
      }
      if m.type == .card && (m.limit < 0 || m.limit.isNaN) {
        throw Problem("Kart limiti negatif olamaz.")
      }
    }
    if e.kind == .statement {
      guard let id = m.account, let card = rows[id], card.kind == .account,
        card.money?.type == .card,
        card.money?.currency == m.currency, card.deleted == nil
      else { throw Problem("Ekstre için aynı para biriminde bir kredi kartı seçin.") }
      guard let cut = e.start, let due = e.deadline,
        Calendar.book.day(due) >= Calendar.book.day(cut),
        m.minimum >= 0, m.minimum <= m.amount
      else {
        throw Problem(
          "Kesim ve son ödeme tarihlerini, ekstre tutarını ve asgari ödemeyi denetleyin.")
      }
    }
  }
  // The user supplies the total payable. No inferred interest or bank transactions.
  static func paymentPlan(_ e: Entry) throws -> [Entry] {
    guard let m = e.money, m.action == .debt, e.kind == .movement, !e["loanParts"].isEmpty else {
      return try purchasePlan(e)
    }
    guard e.revision == 0, let count = Int(e["loanParts"]), let first = e.start, e.rule == nil,
      e.status == .planned
    else {
      throw Problem(
        "Taksit planı için ilk vadeyi girin, Planlandı durumunu seçin ve tekrarı kapatın.")
    }
    let parts = try installments(m.amount, count, m.currency)
    return try parts.enumerated().map { i, amount in
      guard let due = Calendar.book.date(byAdding: .month, value: i, to: first) else {
        throw Problem("Vade tarihi geçersiz.")
      }
      var part = e
      if i > 0 { part.id = UUID.stable(e.id.uuidString + "-loan-" + String(i)) }
      part.title = e.title + " · " + String(i + 1) + "/" + String(count)
      part.start = due
      part.end = nil
      part.deadline = nil
      part.money?.amount = amount
      part.fields.removeValue(forKey: "loanParts")
      return part
    }
  }
}

struct FinanceHistory {
  struct Month: Identifiable {
    let id: Date
    var income: Decimal = 0
    var expense: Decimal = 0
  }
  var months: [Month]
  var categories = [String: Decimal]()
  var recent = [Entry]()
  var upcoming = [Entry]()
  init(_ records: [Entry], currency: Currency, now: Date = .now, calendar c: Calendar = .book) {
    let thisMonth = c.dateInterval(of: .month, for: now)!.start
    months = (-5...0).map { Month(id: c.date(byAdding: .month, value: $0, to: thisMonth)!) }
    var seen = Set<UUID>()
    let rows = records.filter {
      $0.deleted == nil && $0.money?.currency == currency && seen.insert($0.id).inserted
    }
    let moves = rows.filter { $0.kind == .movement && ($0.done || $0.open) }
    let start = moves.compactMap(\.start).min() ?? now
    for x in Schedule.expand(moves, start, c.day(now, 32), calendar: c) {
      guard let m = x.money, let d = x.start else { continue }
      if x.open {
        if [.repay, .debt, .expense].contains(m.action) { upcoming.append(x) }
        continue
      }
      guard d <= now else { continue }
      recent.append(x)
      guard let i = months.firstIndex(where: { c.isDate($0.id, equalTo: d, toGranularity: .month) })
      else { continue }
      switch m.action {
      case .income: months[i].income += m.amount
      case .expense, .purchase:
        months[i].expense += m.amount
        if d >= thisMonth {
          categories[x.category.isEmpty ? "Diğer" : x.category, default: 0] += m.amount
        }
      case .refund: months[i].expense -= m.amount
      default: break
      }
    }
    recent.sort { ($0.start ?? .distantPast) > ($1.start ?? .distantPast) }
    upcoming += rows.filter { $0.kind == .statement && $0.open && $0.deadline != nil }
    upcoming.sort { Self.due($0) < Self.due($1) }
  }
  static func due(_ x: Entry) -> Date {
    (x.kind == .statement ? x.deadline : x.start) ?? .distantFuture
  }
}
