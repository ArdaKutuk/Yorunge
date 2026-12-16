import SwiftUI
import UniformTypeIdentifiers

struct ImportPlan: View {
  @EnvironmentObject var book: BookModel
  @State private var rows = [Entry]()
  @State private var conflicts = [UUID: String]()
  @State private var source: URL?
  @State private var choosing = false
  @State private var loading = false
  @State private var saving = false

  var body: some View {
    let available = Importer.new(rows, book.snapshot)
    let ids = Set(available.map(\.id))
    let warningCount = conflicts.keys.filter { ids.contains($0) }.count
    let grouped = Dictionary(grouping: rows, by: \.kind)
    List {
      Section("JSON dosyası") {
        Text(
          "Planınızı seçin ve kayıtları inceleyin. Onay verdiğinizde yalnızca yeni kayıtlar eklenir."
        )
        Button("Dosya seç") { choosing = true }.disabled(loading || saving)
        if loading { ProgressView("Plan inceleniyor…") }
        if rows.isEmpty && !loading {
          DisclosureGroup("Dosya biçimi") {
            Text("Her kaydın benzersiz bir anahtarı (key), türü (kind) ve başlığı (title) olmalı.")
            Text(verbatim: #"[{"key":"liste-1","kind":"Görev","title":"Kitap seç"}]"#)
              .font(.body.monospaced()).textSelection(.enabled)
          }
        }
      }
      if !rows.isEmpty {
        Section("Önizleme") {
          Text(source?.lastPathComponent ?? "")
          Text("\(rows.count) kayıt · \(available.count) yeni · \(warningCount) uyarı")
          if rows.count != available.count {
            Text("Kayıtlı veya silinmiş anahtarlar ve silinmiş üst kayıtlara bağlı öğeler atlanır.")
          }
          if warningCount > 0 {
            Text("Uyarıları gözden geçirin. İçe aktarırken saatler değişmez.")
          }
          Button("\(available.count) yeni kaydı içe aktar") {
            saving = true
            book.save(available, onFailure: { saving = false }) {
              saving = false
              book.message = "\(available.count) kayıt eklendi."
            }
          }.disabled(available.isEmpty || saving || loading)
        }
        ForEach(grouped.keys.sorted { $0.rawValue < $1.rawValue }, id: \.self) { kind in
          let list = grouped[kind] ?? []
          DisclosureGroup(kind.rawValue + " · \(list.count)") {
            ForEach(list) { item in
              VStack(alignment: .leading) {
                Text(item.title)
                if let date = item.date { Text(date.short + " " + date.clock).font(.caption) }
                if !item.notes.isEmpty { Text(item.notes).font(.caption) }
                if !item.link.isEmpty { Text(verbatim: item.link).font(.caption) }
                if kind == .word { Text(item["meaning"]) }
                if !ids.contains(item.id) {
                  Text("Atlanacak").foregroundStyle(.secondary)
                } else if let issue = conflicts[item.id] {
                  Text(issue).foregroundStyle(.orange)
                }
              }
            }
          }
        }
      }
    }
    .navigationTitle("Plan içe aktar")
    .fileImporter(isPresented: $choosing, allowedContentTypes: [.json]) { result in
      do {
        let url = try result.get()
        rows = []
        conflicts = [:]
        source = url
        loading = true
        load(url)
      } catch { book.message = error.localizedDescription }
    }
  }

  private func load(_ url: URL) {
    let planner = book.planner
    let known = book.schedule
    let snapshot = book.snapshot
    Task {
      defer { loading = false }
      do {
        let result = try await Task.detached(priority: .userInitiated) {
          let access = url.startAccessingSecurityScopedResource()
          defer { if access { url.stopAccessingSecurityScopedResource() } }
          let list = try Importer.read(url)
          let missing = Importer.new(list, snapshot)
          let warnings = Importer.warnings(for: missing, schedule: known, planner: planner)
          return (list, warnings)
        }.value
        rows = result.0
        conflicts = result.1
      } catch { book.message = error.localizedDescription }
    }
  }
}
