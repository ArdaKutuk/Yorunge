import Foundation
import Testing

@testable import Book

@Test func accounting() throws {
  let now = Date()
  let date = now.addingTimeInterval(-1)
  func account(_ type: AccountType, _ value: Decimal = 0) -> Entry {
    Entry(kind: .account, title: "Test", money: Money(type: type, amount: value))
  }
  let cash = account(.cash, 10000)
  let other = account(.saving)
  let card = account(.card)
  let debt = account(.debt, 500)
  let accounts = [cash, other, card, debt]
  func move(_ action: Action, _ amount: Decimal, _ target: Entry? = nil) -> Entry {
    Entry(
      kind: .movement, title: "Test", start: date, status: .done,
      money: Money(
        action: action, amount: amount, account: action == .purchase ? card.id : cash.id,
        other: target?.id))
  }
  func ledger(_ moves: [Entry]) -> Balance {
    Balance(accounts + moves, .TRY, now: now, through: now.addingTimeInterval(86400))
  }
  let transfer = move(.transfer, 2000, other)
  #expect(ledger([transfer]).cash == 10000)
  #expect(ledger([transfer]).spent == 0)
  let purchase = move(.purchase, 1000)
  let bill = Balance([cash, card, purchase], .TRY, now: now, through: now)
  #expect(bill.cash == 10000 && bill.debt == 1000 && bill.spent == 1000)
  let payment = move(.repay, 1000, card)
  let settled = Balance([cash, card, purchase, payment], .TRY, now: now, through: now)
  #expect(settled.cash == 9000 && settled.debt == 0 && settled.spent == 1000)
  var salary = move(.income, 20000)
  salary.status = .planned
  #expect(ledger([salary]).cash == 10000)
  #expect(ledger([salary]).forecast.last?.balance == 30000)
  salary.status = .done
  #expect(ledger([salary, salary]).cash == 30000)
  #expect(try Ledger.installments(1000, 3, .TRY) == [333.34, 333.33, 333.33])
  #expect(try Ledger.installments(1000, 3, .JPY) == [334, 333, 333])
  #expect(ledger([move(.debt, 200, debt)]).debt == 300)
  var expense = move(.expense, 200)
  #expect(ledger([expense, move(.refund, 50)]).spent == 150)
  expense.deleted = now
  #expect(ledger([expense]).cash == 10000)
  expense.deleted = nil
  expense.money?.amount = 300
  #expect(ledger([expense]).cash == 9700)
  expense.money?.currency = .USD
  #expect(ledger([expense]).cash == 10000)
  #expect(throws: Problem.self) { try Integrity.check(Snapshot(), accounts + [expense], []) }
  #expect(ledger([move(.save, 100, other)]).spent == 0)
  var recurring = move(.expense, 250)
  recurring.rule = RepeatRule(frequency: .day)
  recurring.status = .started
  #expect(ledger([recurring]).forecast.last?.balance == 9500)
}

@Test func financePlanner() throws {
  let c = Calendar.book
  let first = c.date(from: DateComponents(year: 2026, month: 1, day: 31))!
  let feb = c.date(from: DateComponents(year: 2026, month: 2, day: 28))!
  #expect(BankCatalog.nextDay(31, from: c.day(first, 1)) == feb)
  #expect(Set(BankCatalog.names).count == 10)
  let cash = Entry(kind: .account, title: "Vadesiz", money: Money(amount: 1500))
  let loan = Entry(kind: .account, title: "Kredi", money: Money(type: .debt, amount: 1000))
  var card = Entry(kind: .account, title: "Kart", money: Money(type: .card, limit: 3000))
  var draft = Entry(
    kind: .movement, title: "Kredi", start: first,
    money: Money(action: .debt, amount: 1000, account: cash.id, other: loan.id))
  draft["loanParts"] = "3"
  var plan = try Ledger.paymentPlan(draft)
  #expect(plan.count == 3 && plan[1].start == feb && plan[2].start == c.day(feb, 31))
  #expect(plan.compactMap { $0.money?.amount }.reduce(0, +) == 1000)
  #expect(Set(plan.map(\.id)).count == 3)
  draft.status = .done
  #expect(throws: Problem.self) { try Ledger.paymentPlan(draft) }
  var statement = Entry(
    kind: .statement, title: "Ekstre", start: first, deadline: feb,
    money: Money(amount: 130, minimum: 20, account: card.id))
  let rows = [cash, loan, card, statement]
  try Integrity.check(Snapshot(), rows + plan, [])
  let before = Balance(rows + plan, .TRY, now: first, through: c.day(feb, 32))
  #expect(before.debt == 1000 && before.cash == 1500 && before.outgoing == 1000)
  plan[0].status = .done
  let after = Balance(rows + plan, .TRY, now: first, through: c.day(feb, 32))
  #expect(after.debt == 666.66 && after.cash == 1166.66 && after.spent == 0)
  var buy = Entry(
    kind: .movement, title: "Test", start: first, status: .done,
    money: Money(action: .purchase, amount: 130, account: card.id))
  buy.category = "Market"
  let history = FinanceHistory(rows + plan + [buy, buy], currency: .TRY, now: first)
  #expect(history.months.last?.expense == 130 && history.categories["Market"] == 130)
  #expect(history.recent.count == 2 && history.upcoming.count == 2)
  statement.money?.account = cash.id
  #expect(throws: Problem.self) { try Integrity.check(Snapshot(), [cash, statement], []) }
  card["last4"] = "12345"
  #expect(throws: Problem.self) { try Integrity.check(Snapshot(), [card], []) }
}
