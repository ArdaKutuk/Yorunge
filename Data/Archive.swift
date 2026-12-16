import CommonCrypto
import CoreText
import CryptoKit
import Foundation
import PDFKit

struct Archive: Codable {
  var version = 1
  var entries: [Entry]
  var files: [UUID: Data]
  var erased: Set<UUID>
  private static func key(_ password: String, _ salt: Data) throws -> SymmetricKey {
    guard password.count >= 10 else { throw Problem("En az 10 karakterlik parola kullanın.") }
    var bytes = [UInt8](repeating: 0, count: 32)
    let status = password.withCString { p in
      salt.withUnsafeBytes { s in
        CCKeyDerivationPBKDF(
          CCPBKDFAlgorithm(kCCPBKDF2), p, password.utf8.count,
          s.bindMemory(to: UInt8.self).baseAddress, salt.count,
          CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600000, &bytes, 32)
      }
    }
    guard status == kCCSuccess else { throw Problem("Anahtar üretilemedi.") }
    return SymmetricKey(data: bytes)
  }
  func encode(_ password: String) throws -> Data {
    let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
    let key = try Self.key(password, salt)
    let box = try AES.GCM.seal(JSONEncoder().encode(self), using: key)
    guard let payload = box.combined else { throw Problem("Şifreleme başarısız.") }
    return Data("YO01".utf8) + salt + payload
  }
  static func decode(_ data: Data, _ password: String) throws -> Archive {
    guard data.count > 48, data.prefix(4) == Data("YO01".utf8) else {
      throw Problem("Yedek biçimi tanınmadı.")
    }
    let key = try key(password, data.subdata(in: 4..<20))
    let decoded = try AES.GCM.open(AES.GCM.SealedBox(combined: data.dropFirst(20)), using: key)
    let a = try JSONDecoder().decode(Self.self, from: decoded)
    guard a.version == 1, Set(a.entries.map(\.id)).count == a.entries.count,
      a.entries.allSatisfy({ x in
        !a.erased.contains(x.id) && (x.attachment.map { a.files[$0] != nil } ?? true)
      })
    else { throw Problem("Yedek tutarsız.") }
    try Integrity.check(Snapshot(), a.entries, [])
    return a
  }
  func missing(_ s: Snapshot) -> [Entry] {
    entries.filter { s.rows[$0.id] == nil && !s.erased.contains($0.id) }.map {
      var x = $0
      x.revision = 0
      return x
    }
  }
}
enum PrintEngine {
  static func render(_ title: String, _ lines: [String], password: String = "") throws -> Data {
    let data = NSMutableData()
    var page = CGRect(x: 0, y: 0, width: 595, height: 842)
    var info = [String: Any]()
    if !password.isEmpty {
      info[kCGPDFContextUserPassword as String] = password
      info[kCGPDFContextOwnerPassword as String] = password
    }
    guard let sink = CGDataConsumer(data: data),
      let context = CGContext(consumer: sink, mediaBox: &page, info as CFDictionary)
    else { throw Problem("PDF oluşturulamadı.") }
    func attributed(_ s: String, _ size: CGFloat) -> NSAttributedString {
      NSAttributedString(
        string: s,
        attributes: [
          NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName(
            "Helvetica" as CFString, size, nil)
        ])
    }
    let body = attributed(lines.joined(separator: "\n\n") + "\n", 11)
    let setter = CTFramesetterCreateWithAttributedString(body)
    let path = CGPath(rect: CGRect(x: 42, y: 55, width: 511, height: 690), transform: nil)
    var index = 0
    var pageNo = 1
    repeat {
      context.beginPDFPage(nil)
      context.textPosition = CGPoint(x: 42, y: 780)
      CTLineDraw(
        CTLineCreateWithAttributedString(attributed("Yörünge   /   " + title, 18)), context)
      context.textPosition = CGPoint(x: 42, y: 28)
      CTLineDraw(
        CTLineCreateWithAttributedString(attributed("\(Date().short)      •      \(pageNo)", 10)),
        context)
      let frame = CTFramesetterCreateFrame(setter, CFRange(location: index, length: 0), path, nil)
      CTFrameDraw(frame, context)
      let n = CTFrameGetVisibleStringRange(frame).length
      context.endPDFPage()
      guard n > 0 else { throw Problem("Sayfaya sığmayan metin.") }
      index += n
      pageNo += 1
    } while index < body.length
    context.closePDF()
    return data as Data
  }
}
