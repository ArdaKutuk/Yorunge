import SwiftUI
import UniformTypeIdentifiers

struct Holidays: View {
  @EnvironmentObject var book: BookModel
  @State var preview = [Entry]()
  @State var choosing = false
  var body: some View {
    List {
      Section("Türkiye • Resmî tatiller") {
        Link(
          "Kamu İhale Kurumu • 2027 tarihleri",
          destination: URL(
            string:
              "https://ekap.kik.gov.tr/EKAP/Vatandas/KurulKararGoster.aspx?KararId=171f2f60c369e8798480e21d3ca37b41009960dc6ff8d526cd9124e89f58ef50"
          )!)
        Link(
          "2429 sayılı Kanun",
          destination: URL(string: "https://mevzuat.adalet.gov.tr/mevzuat/104952")!)
        Button("Başka bir JSON dosyası seç") { choosing = true }
        let new = Importer.new(preview, book.snapshot)
        Button("\(new.count) yeni etkinliği ekle") { book.save(new) }.disabled(new.isEmpty)
        Text("Mevcut planlar taşınmaz. Düzeltmeleri Takvim’den yapabilirsiniz.")
      }
      ForEach(preview) { e in Text((e.start?.short ?? "") + " · " + e.title) }
    }.onAppear {
      if let url = Bundle.main.url(forResource: "Holidays", withExtension: "json") { read(url) }
    }
    .fileImporter(isPresented: $choosing, allowedContentTypes: [.json]) { result in
      do { read(try result.get()) } catch { book.message = error.localizedDescription }
    }
  }
  func read(_ url: URL) {
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    do {
      let data = try JSONDecoder().decode([[String]].self, from: Data(contentsOf: url))
      let iso = ISO8601DateFormatter()
      preview = try data.map { row -> Entry in
        guard row.count == 4, let a = iso.date(from: row[0] + "T" + row[2] + ":00+03:00"),
          let b = iso.date(from: row[3] + "T00:00:00+03:00"), a < b
        else { throw Problem("Tatil tarihi geçersiz.") }
        return Entry(
          id: .stable("holiday" + row[0] + row[1]), kind: .event, title: row[1], source: "TR",
          category: "Resmî tatil", start: a, end: b, zone: "Europe/Istanbul",
          allDay: row[2] == "00:00", excluded: true)
      }
    } catch {
      preview = []
      book.message = error.localizedDescription
    }
  }
}
