import Foundation
import Testing

@testable import Book

@Test func recurrenceAndPlanning() throws {
  var c = Calendar.book
  c.timeZone = TimeZone(identifier: "Europe/Berlin")!
  let d = c.date(from: DateComponents(year: 2024, month: 1, day: 31, hour: 9))!
  var entry = Entry(
    kind: .task, title: "T", start: d, estimate: 60, rule: RepeatRule(frequency: .month, count: 3))
  func occurrences() -> [Entry] { Schedule.expand([entry], d, c.day(d, 400), calendar: c) }
  let dates = occurrences().map { c.component(.month, from: $0.start!) }
  #expect(dates == [1, 3, 5])
  entry.rule = RepeatRule(frequency: .week, interval: 2, count: 8)
  #expect(occurrences().allSatisfy { c.component(.hour, from: $0.start!) == 9 })
  let changes = Schedule.change(occurrences()[2], base: entry, scope: .one)
  entry = changes[0]
  #expect(occurrences().count == 7)
  entry.rule = nil
  entry.start = c.at(d, 600)
  entry.end = c.at(d, 1020)
  entry.kind = .duty
  entry.category = "İş"
  let study = Entry(kind: .study, title: "S", start: d, estimate: 60)
  #expect(Planner(c: c).conflicts(study, [entry]).isEmpty)
  let p = Planner(c: c, weekdayMax: 90, afterWorkOnly: true)
  #expect(!p.conflicts(study, [entry]).isEmpty)
  let choices = p.options(study, [entry], from: d, days: 1)
  #expect(choices.count == 5 && choices.allSatisfy { $0 >= entry.end! })
  var second = study
  second.id = UUID()
  second.start = c.at(d, 610)
  #expect(!p.conflicts(second, [study], catchUp: true).isEmpty)
  second.start = c.at(d, 615)
  #expect(p.conflicts(second, [study], catchUp: true).isEmpty)
  #expect(!p.conflicts(second, [study]).isEmpty)
  let vacation = Entry(
    kind: .vacation, title: "Tatil", start: c.day(d), end: c.day(d, 2), allDay: true)
  #expect(p.options(study, [vacation], from: d, days: 1).isEmpty)
  #expect(p.split(study, [], from: d).count == 2)
  let leap = c.date(from: DateComponents(year: 2024, month: 2, day: 29, hour: 23, minute: 45))!
  entry.start = leap
  entry.end = leap.addingTimeInterval(1800)
  #expect(Schedule.expand([entry], c.day(leap, 1), c.day(leap, 2)).count == 1)
  entry.rule = RepeatRule(frequency: .year)
  #expect(Schedule.expand([entry], leap, c.day(leap, 1500), calendar: c).count == 2)
}
