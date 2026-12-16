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
