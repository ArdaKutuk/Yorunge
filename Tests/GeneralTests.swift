import Foundation
import Testing

@testable import Book

@Test func categoriesAreUserDefined() {
  let rows = [
    Entry(kind: .category, title: "Müzik"),
    Entry(kind: .category, title: "İş"),
    Entry(kind: .category, title: "Eski", status: .done),
  ]
  let names = Category.names(rows)
  #expect(names.contains("Müzik"))
  #expect(names.filter { $0 == "İş" }.count == 1)
  #expect(!names.contains("Eski"))
  let now = Date()
  let item = Entry(kind: .task, title: "Test", category: "Rutin", start: now)
  let category = Entry(kind: .category, title: item.category, excluded: true)
  let start = now.addingTimeInterval(-60)
  #expect(Metrics([item], start, now.addingTimeInterval(60), now: now).tasks.count == 1)
  #expect(Metrics([item, category], start, now.addingTimeInterval(60), now: now).tasks.isEmpty)
}

@Test func customLearningGoals() throws {
  var text = Entry(kind: .writing, title: "Öykü")
  try text.validate()
  text["wordGoal"] = "500"
  text["timeGoal"] = "30"
  try text.validate()
  text["timeGoal"] = "-1"
  #expect(throws: Problem.self) { try text.validate() }

  let quiz = Entry(kind: .exam, title: "Quiz", fields: ["weight": "25", "grade": "90"])
  let project = Entry(kind: .project, title: "Proje", fields: ["weight": "75", "grade": "80,0"])
  #expect(Study.weightedGrade([quiz, project]) == 82.5)
  #expect(Study.weightedGrade([]) == nil)
}

@Test func documentedExample() throws {
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
  let text = try String(contentsOf: root.appendingPathComponent("Docs/IMPORT.md"), encoding: .utf8)
  let example = try #require(
    text.components(separatedBy: "```json").dropFirst().first?.components(separatedBy: "```").first)
  let rows = try Importer.decode(Data(example.utf8))
  #expect(rows.count == 3)
  #expect(rows[1].parent == rows[0].id)
  #expect(rows[1].category == Category.learning)
}
