import Foundation
import Testing

@testable import Book

@Test func persistence() async throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString, isDirectory: true)
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: url) }
  let db = url.appendingPathComponent("test.sqlite")
  let parent = Entry(kind: .course, title: "Test")
  var child = Entry(kind: .lesson, title: "Ders", parent: parent.id)
  child.attachment = UUID()
  let store = try Store(url: db)
  try await store.write([child, parent], files: [child.attachment!: Data([42])])
  let other = try Store(url: db)
  let s = try await other.read()
  #expect(s.rows.count == 2)
  #expect(s.rows[child.id]?.parent == parent.id)
  let data = try await other.file(child.attachment!)
  #expect(data == Data([42]))
  await #expect(throws: Problem.self) { try await other.write([parent]) }
  child = s.rows[child.id]!
  child.deleted = Date()
  try await other.write([child])
  let deleted = try await other.read()
  #expect(deleted.rows[child.id]?.deleted != nil)
  child = deleted.rows[child.id]!
  child.deleted = nil
  try await other.write([child])
  let restored = try await other.read()
  #expect(restored.rows[child.id]?.deleted == nil)
  try await other.write([], purge: [child.id])
  await #expect(throws: Problem.self) { try await store.write([child]) }
}
