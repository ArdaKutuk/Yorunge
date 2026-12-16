import Foundation

/// Legacy stores held plain Entry JSON. Keep this reader until all devices have migrated.
enum RecordCodec {
  private struct Envelope: Codable {
    let schema: Int
    let value: Entry
  }
  private struct Header: Decodable { let schema: Int? }
  static func encode(_ entry: Entry) throws -> Data {
    try JSONEncoder().encode(Envelope(schema: 1, value: entry))
  }
  static func decode(_ bytes: Data) throws -> Entry {
    let decoder = JSONDecoder()
    switch try decoder.decode(Header.self, from: bytes).schema {
    case nil: return try decoder.decode(Entry.self, from: bytes)
    case 1: return try decoder.decode(Envelope.self, from: bytes).value
    default: throw Problem("Bu kayıt için daha yeni bir Yörünge sürümü gerekiyor.")
    }
  }
}
