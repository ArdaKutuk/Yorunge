import SwiftUI
import UniformTypeIdentifiers

struct ExportFile: FileDocument {
  static var readableContentTypes: [UTType] { [.data, .pdf] }
  var data: Data
  init(_ value: Data) { data = value }
  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}
struct Transfer: View {
  @EnvironmentObject var book: BookModel
  @State var password = ""
  @State var exporting = false
  @State var importing = false
  @State var archive: Archive?
  @State var file: ExportFile?
  @State var pdf = false
  @State var report = 0
  @State var date = Date()
  @State var busy = false
  @AppStorage("currency") var currency = Currency.TRY
  let reports = [
    "Günlük plan", "Haftalık plan", "Aylık plan", "Eğitim", "Dil çalışmaları", "Finans",
    "Nakit tahmini",
    "Antrenman", "Verimlilik",
  ]
  var body: some View {
    Form {
      if book.protected || book.hidden {
        Text("Yedek ve raporlar için Finans ekranında tutarları görünür yapın.")
      } else {
        Section("Şifreli yedek") {
          SecureField("Parola (en az 10 karakter)", text: $password)
          Button("Yedekle") { backup() }
          Button("Yedeği incele") { importing = true }
          if let archive {
            let missing = archive.missing(book.snapshot)
            Text("\(archive.entries.count) kayıt · \(missing.count) yeni. Var olanlar değişmez.")
            Button("Yalnız eksikleri ekle") {
              let ids = Set(missing.compactMap(\.attachment))
              let tombstones = archive.erased.subtracting(book.snapshot.rows.keys).subtracting(
                book.snapshot.erased)
              book.save(
                missing, purge: tombstones, files: archive.files.filter { ids.contains($0.key) },
                after: {
                  self.archive = nil
                  book.message = "Yedek birleştirildi."
                })
            }.disabled(missing.isEmpty)
          }
        }
        Section("PDF") {
          Picker("Rapor", selection: $report) {
            ForEach(reports.indices, id: \.self) { Text(reports[$0]).tag($0) }
          }
          DatePicker("Rapor veya tahmin tarihi", selection: $date, displayedComponents: .date)
          Text(
            "Finans raporlarında parola zorunlu. Diğerleri parola alanı boşsa şifresiz kaydedilir.")
          Button("PDF kaydet") { render() }
        }
        if busy { ProgressView() }
      }
    }.formStyle(.grouped).disabled(busy)
      .fileExporter(
        isPresented: $exporting, document: file, contentType: pdf ? .pdf : .data,
        defaultFilename: pdf ? "Yörünge.pdf" : "Yörünge.yorunge"
      ) { r in
        if case .failure(let error) = r { book.message = error.localizedDescription }
        file = nil
      }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { r in
        let pass = password
        busy = true
        archive = nil
        Task {
          defer { busy = false }
          do {
            let url = try r.get()
            archive = try await Task.detached {
              let access = url.startAccessingSecurityScopedResource()
              defer { if access { url.stopAccessingSecurityScopedResource() } }
              return try Archive.decode(Data(contentsOf: url), pass)
            }.value
          } catch { book.message = "Yedek okunamadı. Parolayı ve dosyayı kontrol edin." }
        }
      }
  }
  func backup() {
    let rows = Array(book.snapshot.rows.values)
    let erased = book.snapshot.erased
    let pass = password
    busy = true
    Task {
      defer { busy = false }
      do {
        guard let store = book.store, book.snapshot.conflicts.isEmpty else {
          throw Problem("Önce veri çakışmalarını çözün.")
        }
        var assets = [UUID: Data]()
        for id in Set(rows.compactMap(\.attachment)) { assets[id] = try await store.file(id) }
        let payload = Archive(entries: rows, files: assets, erased: erased)
        file = ExportFile(try await Task.detached { try payload.encode(pass) }.value)
        pdf = false
        exporting = true
      } catch { book.message = error.localizedDescription }
    }
  }
  func render() {
    let c = Calendar.book
    let span = c.dateInterval(
      of: [Calendar.Component.day, .weekOfYear, .month][min(report, 2)], for: date)!
    var rows = book.between(span.start, span.end)
    var lines = [String]()
    switch report {
    case 3: rows = book.items.filter { $0.kind == .chapter || $0.kind == .study }
    case 4: rows = book.items.filter { $0.category == Category.language || $0.kind.language }
    case 5, 6:
      guard password.count >= 10, book.snapshot.conflicts.isEmpty else {
        book.message = "Parola girin ve finans çakışmalarını çözün."
        return
      }
      let b = Balance(book.items, currency, through: c.day(date, 1).addingTimeInterval(-1))
      rows = []
      lines = [
        "Nakit " + currency.format(b.cash), "Borç " + currency.format(b.debt),
        "Aylık gelir " + currency.format(b.income), "Aylık gider " + currency.format(b.spent),
      ]
      if report == 6 {
        lines += b.forecast.map {
          ($0.entry.start?.short ?? "") + "  " + $0.entry.title + "  " + currency.format($0.change)
            + " → " + currency.format($0.balance)
        }
      }
    case 7: rows = book.items.filter { $0.kind == .workout || $0.kind == .set }
    case 8:
      let m = Metrics(book.items, span.start, span.end)
      lines = [
        "Plan \(m.planned) dk   Gerçek \(m.actual) dk   Gelişim \(m.score(false).map{String($0)} ?? "—")"
      ]
      rows = m.tasks
    default: break
    }
    for x in rows {
      let time = x.date.map { $0.short + " " + $0.clock } ?? ""
      lines.append(
        [time, x.title, x.status.rawValue, x["score"], x["weight"], x["reps"], x.notes].filter {
          !$0.isEmpty
        }.joined(separator: "  ·  "))
    }
    do {
      file = ExportFile(try PrintEngine.render(reports[report], lines, password: password))
      pdf = true
      exporting = true
    } catch { book.message = error.localizedDescription }
  }
}
