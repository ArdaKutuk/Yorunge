import Foundation
import Testing

@testable import Book

@Test func recurringExceptionsAndDST() throws {
  var c = Calendar.book
  c.timeZone = TimeZone(identifier: "America/New_York")!
  let start = c.date(from: DateComponents(year: 2026, month: 3, day: 6, hour: 10))!
  let original = Entry(
    kind: .task, title: "Test", start: start, zone: c.timeZone.identifier,
    rule: RepeatRule(frequency: .day, count: 7))
  func expand(_ entries: [Entry]) -> [Entry] {
    Schedule.expand(entries, start, c.day(start, 30), calendar: c)
  }
  let rows = expand([original])
  #expect(rows.count == 7)
  #expect(rows[2].date!.timeIntervalSince(rows[1].date!) == 23 * 3600)
  var edit = rows[3]
  edit.title = "Edited"
  let future = expand(Schedule.change(edit, base: original, scope: .future))
  #expect(future.count == 7 && future.filter { $0.title == "Edited" }.count == 4)
  let single = expand(Schedule.change(edit, base: original, scope: .one))
  #expect(single.count == 7 && single.filter { $0.title == "Edited" }.count == 1)
  let entire = expand(Schedule.change(edit, base: original, scope: .all))
  #expect(entire.count == 7 && entire.allSatisfy { $0.title == "Edited" })
  var weekly = original
  weekly.rule = RepeatRule(frequency: .week, days: [2, 4])
  #expect(expand([weekly]).allSatisfy { [2, 4].contains(c.component(.weekday, from: $0.date!)) })
  var overdue = original
  overdue.rule = nil
  #expect(overdue.late(c.day(start, 1)))
  #expect(!overdue.late(start))
}
@Test func purchaseAndPartialPayment() throws {
  let cash = Entry(kind: .account, title: "A", money: Money(amount: 10000))
  let card = Entry(kind: .account, title: "B", money: Money(type: .card, limit: 2000))
  let now = Date()
  let c = Calendar.book
  let purchase = Entry(
    kind: .movement, title: "X", start: c.day(now, -1), deadline: c.day(now, 1), status: .done,
    fields: ["parts": "3"],
    money: Money(action: .purchase, amount: 1000, account: card.id, other: cash.id))
  var rows = [cash, card] + (try Ledger.purchasePlan(purchase))
  try Integrity.check(Snapshot(), rows, [])
  let summary = Balance(rows, .TRY, now: now, through: c.day(now, 100))
  #expect(summary.spent == 1000 && summary.cash == 10000 && summary.debt == 1000)
  #expect(summary.forecast.count == 3 && summary.forecast.last?.balance == 9000)
  rows[3].status = .done
  rows[3].start = now
  let partial = Balance(rows, .TRY, now: now, through: c.day(now, 100))
  #expect(
    partial.debt == 666.66 && partial.cash == 9666.66 && partial.forecast.last?.balance == 9000)
  rows[2].deleted = now
  #expect(throws: Problem.self) { try Integrity.check(Snapshot(), rows, []) }
  var bad = card
  bad.money?.amount = 0.001
  #expect(throws: Problem.self) { try bad.validate() }
}
@Test func bulkCalendar() throws {
  let now = Date()
  let c = Calendar.book
  let rows = (0..<10000).map { i in
    Entry(kind: .task, title: "T", start: c.dateByAddingDays(-i, to: now))
  }
  let start = ContinuousClock.now
  let week = Schedule.expand(rows, c.day(now, -6), c.day(now, 1))
  #expect(week.count == 7)
  print("10k calendar lookup", start.duration(to: .now))
}
@Test func offlineConflicts() async throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }
  let db = try Store(url: directory.appendingPathComponent("isolated.sqlite"))
  let account = Entry(kind: .account, title: "A", money: Money())
  try await db.write([account])
  var local = try await db.read().rows[account.id]!
  var stale = local
  local.title = "B"
  stale.title = "C"
  try await db.write([local])
  await #expect(throws: Problem.self) { try await db.write([stale]) }
  let snapshot = try await db.read()
  #expect(snapshot.rows.count == 1 && snapshot.rows[account.id]?.title == "B")
  #expect(db.cloud == nil)
}
@Test func migration() throws {
  let e = Entry(
    kind: .account, title: "legacy", money: Money(amount: Decimal(string: "9876543210.11")!))
  let migrated = try RecordCodec.decode(JSONEncoder().encode(e))
  #expect(migrated == e)
  #expect(try RecordCodec.decode(RecordCodec.encode(migrated)) == e)
  #expect(throws: Problem.self) { try RecordCodec.decode(Data(#"{"schema":999}"#.utf8)) }
}
