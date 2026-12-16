import Foundation
import PDFKit
import Testing

@testable import Book

@Test func importedPlan() async throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let url = dir.appendingPathComponent("sample.json")
  let sample = """
    [
      {"key":"quick","kind":"Kurs","title":"Örnek kurs"},
      {"key":"week","kind":"Çalışma","title":"Okuma","parent":"quick",
       "date":"2030-02-21T19:30:00+02:00","minutes":45},
      {"key":"note","kind":"Not","title":"Konu özeti","parent":"week"},
      {"key":"word","kind":"Kelime","title":"A","fields":{"meaning":"B"}}
    ]
    """
  try Data(sample.utf8).write(to: url)
  let rows = try Importer.read(url)
  #expect(rows.count == 4)
  #expect(rows[0].id != UUID.stable("quick"))
  #expect(rows[0].date == nil)
  #expect(rows[1].parent == rows[0].id)
  #expect(rows[1].start == ISO8601DateFormatter().date(from: "2030-02-21T17:30:00Z"))
  #expect(rows[1].duration == 45)
  #expect(rows[1].zone.isEmpty)
  #expect(rows[3]["meaning"] == "B")
  let db = try Store(url: dir.appendingPathComponent("isolated.sqlite"))
  let empty = try await db.read()
  #expect(empty.rows.isEmpty)
  try await db.write(Importer.new(rows, empty))
  let snapshot = try await db.read()
  #expect(snapshot.rows.count == 4)
  let repeated = try Importer.read(url)
  #expect(Importer.new(repeated, snapshot).isEmpty)
  var parent = rows[0]
  let visible = Snapshot(rows: [parent.id: parent])
  #expect(Importer.new(rows, visible).count == 3)
  parent.deleted = .now
  let trashed = Snapshot(rows: [parent.id: parent])
  #expect(Importer.new(rows, trashed) == [rows[3]])
  #expect(Importer.new(rows, Snapshot(erased: [parent.id])) == [rows[3]])
}

@Test func rejectInvalidPlans() {
  let invalid = [
    "[]",
    "{}",
    #"[{"key":" ","kind":"Görev","title":"X"}]"#,
    #"[{"key":"a","kind":"Not","title":"X"},{"key":" a","kind":"Not","title":"Y"}]"#,
    #"[{"key":"a","kind":"Not","title":"X","parent":"b"}]"#,
    #"[{"key":"a","kind":"Hesap","title":"X"}]"#,
    #"[{"key":"a","kind":"Görev","title":"X","date":"2030-02-30T12:00:00Z"}]"#,
    #"[{"key":"a","kind":"Görev","title":"X","date":"2030-01-01T12:00:00"}]"#,
    #"[{"key":"a","kind":"Görev","title":"X","minutes":10}]"#,
    #"[{"key":"a","kind":"Görev","title":"X","zone":"Invalid/TimeZone"}]"#,
    #"[{"key":"a","kind":"Görev","title":"X","link":"file:///test"}]"#,
    #"[{"key":"a","kind":"Görev","title":"X","fields":{"series":"Y"}}]"#,
  ]
  for text in invalid {
    #expect(throws: Problem.self) { _ = try Importer.decode(Data(text.utf8)) }
  }
}
@Test func timingScoringAndWords() throws {
  let now = Date()
  let start = now.addingTimeInterval(-3600)
  var f = Entry(kind: .focus, title: "F", running: start)
  FocusClock.pause(&f, start.addingTimeInterval(1200))
  f.running = now.addingTimeInterval(-600)
  #expect(FocusClock.seconds(f, now) == 1800)
  #expect(FocusClock.total([f, f], start, now, now) == 30)
  var w = Entry(kind: .word, title: "T")
  let intervals = [1, 3, 7, 14, 30]
  for n in intervals {
    w = Study.review(w, correct: true, intervals: intervals, now: now)
    #expect(w.deadline == Calendar.book.day(now, n))
  }
  w = Study.review(w, correct: false, intervals: intervals, now: now)
  #expect(w["step"] == "4")
  var listening = Entry(
    kind: .listening, title: "T",
    fields: ["total": "40", "correct": "30", "blank": "4", "wrong": "5"])
  #expect(throws: Problem.self) { try listening.validate() }
  listening["wrong"] = "6"
  try listening.validate()
  #expect(Study.accuracy(listening) == 75)
  listening["score"] = "97,5"
  try listening.validate()
  listening["score"] = "100.5"
  #expect(throws: Problem.self) { try listening.validate() }
  var a = Entry(kind: .lesson, title: "A", start: start, priority: 2, progress: 50, estimate: 60)
  let b = Entry(kind: .lesson, title: "B", start: start, priority: 4, estimate: 30, status: .done)
  let duty = Entry(kind: .duty, title: "C", start: start)
  let m = Metrics([a, b, duty], start, now)
  #expect(m.score(false) == 75 && m.score(true) == 0)
  #expect(Study.progress([a, b]) == 50)
  a.excluded = true
  #expect(Metrics([a], start, now).score(false) == nil)
}
@Test func archiveAndReports() throws {
  let x = Entry(kind: .note, title: "çığ öşü İ")
  let backup = Archive(entries: [x], files: [:], erased: [])
  let data = try backup.encode("Secret-12345")
  let restored = try Archive.decode(data, "Secret-12345")
  #expect(restored.entries == [x])
  #expect(restored.missing(Snapshot(rows: [x.id: x])).isEmpty)
  var corrupt = data
  corrupt[41] ^= 1
  #expect(throws: (any Error).self) { try Archive.decode(corrupt, "Secret-12345") }
  let lines = (1...200).map { "\($0) Çalışma • Öğrenci, şubat ve ığdır" }
  let pdf = try PrintEngine.render("Hafta", lines)
  let document = try #require(PDFDocument(data: pdf))
  #expect(document.pageCount > 1)
  #expect(document.string?.contains("200 Çalışma") == true)
  let secret = try PrintEngine.render("Finans", ["Özel"], password: "Secret-12345")
  let encrypted = try #require(PDFDocument(data: secret))
  #expect(encrypted.isLocked)
  #expect(encrypted.unlock(withPassword: "Secret-12345"))
  if let output = ProcessInfo.processInfo.environment["YORUNGE_PDF_PREVIEW"] {
    let page = try #require(document.page(at: 0))
    let im = page.thumbnail(of: CGSize(width: 500, height: 710), for: .mediaBox)
    try NSBitmapImageRep(data: im.tiffRepresentation!)!.representation(
      using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
  }
}
