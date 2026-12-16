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
