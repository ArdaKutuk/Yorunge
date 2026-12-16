import AppKit
import SwiftUI

@main struct Screens {
  @MainActor static func main() async throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let model = BookModel()
    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
      .appendingPathComponent(".build")
    let temp = directory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: temp) }
    let store = try Store(url: temp.appendingPathComponent("isolated.sqlite"))
    model.store = store
    model.loading = false
    model.unlocked = true
    try await model.reload()
    guard model.items.isEmpty && model.schedule.isEmpty && model.trash.isEmpty else {
      throw Problem("Yeni depo boş olmalı.")
    }
    let c = Calendar.book
    let today = c.day(.now)
    for (dark, width, height) in [
      (true, CGFloat(1210), CGFloat(845)), (false, 1100, 760), (true, 780, 550), (true, 1210, 845),
    ] {
      let firstLaunch = model.items.isEmpty
      for (n, p) in Page.allCases.enumerated() {
        if firstLaunch && p != .home { continue }
        if width == 1210 && p != .home && p != .focus { continue }
        model.page = p
        let view = NSHostingView(
          rootView: Root().environmentObject(model).frame(width: width, height: height))
        view.frame = NSRect(x: 0, y: 0, width: width, height: height)
        let window = NSWindow(
          contentRect: view.frame, styleMask: [.titled, .resizable, .closable], backing: .buffered,
          defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = view
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderBack(nil)
        view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(260))
        window.display()
        defer { window.close() }
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
          throw Problem("Render")
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(
          to: directory.appendingPathComponent(
            firstLaunch ? "welcome.png" : "screen-\(width == 1210 ? n+28 : dark ? n+14:n).png")
        )
        guard view.fittingSize.width <= width + 1, view.fittingSize.height <= height + 1 else {
          throw Problem("Layout " + p.rawValue)
        }
        print(p.rawValue, view.fittingSize)
      }
      if firstLaunch {
        let examples = [
          Entry(
            kind: .task, title: "Haftayı planla", category: "İş", start: c.at(today, 540),
            end: c.at(today, 570), status: .done),
          Entry(
            kind: .study, title: "Fotoğrafçılık · Işık ve kompozisyon", category: Category.learning,
            start: c.at(today, 810), end: c.at(today, 855)),
          Entry(
            kind: .workout, title: "Parkta yürüyüş", category: "Spor", start: c.at(today, 1080),
            end: c.at(today, 1125)),
          Entry(
            kind: .event, title: "Kitap kulübü", category: "Sosyal", start: c.at(today, 1200),
            end: c.at(today, 1260)),
          Entry(
            id: .stable("quick"), kind: .note, title: "Hızlı not",
            notes: "Kütüphaneye uğra.\nYeni kitap önerilerini listele."),
        ]
        try await store.write(examples)
        try await model.reload()
        guard model.day(today).count == 4 else { throw Problem("Test günü") }
      }
    }
    model.new(.task)
    guard var e = model.edit else { throw Problem("New task") }
    e.title = "UI test"
    model.save([e])
    for _ in 0..<60 where model.snapshot.rows[e.id] == nil {
      try await Task.sleep(for: .milliseconds(50))
    }
    guard let saved = model.snapshot.rows[e.id] else { throw Problem("Save") }
    model.mark(saved, .done)
    for _ in 0..<60 where model.snapshot.rows[e.id]?.done != true {
      try await Task.sleep(for: .milliseconds(50))
    }
    guard model.snapshot.rows[e.id]?.done == true else { throw Problem("Mark") }
    print("View model task creation and completion passed")
    if !model.message.isEmpty {
      throw Problem(model.message)
    }
  }
}
