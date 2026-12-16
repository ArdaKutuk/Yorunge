import SwiftUI

struct ModulePicker: View {
  @EnvironmentObject var book: BookModel
  var body: some View {
    Form {
      Section {
        ForEach(Page.optional) { page in
          Toggle(
            isOn: Binding(
              get: { book.isVisible(page) },
              set: { book.setVisible(page, $0) })
          ) { Label(page.rawValue, systemImage: page.icon) }
        }
      } header: {
        Text("Görünür bölümler")
      } footer: {
        Text(
          "Gizlediğiniz bölümlerin kayıtları korunur. Tarihli kayıtlar takvimde görünmeye devam eder."
        )
      }
      Section("Tercihler") {
        StartPreferences()
      }
    }.formStyle(.grouped).navigationTitle("Yörünge")
  }
}

struct StartPreferences: View {
  @AppStorage("displayName") private var name = ""
  @AppStorage("openingEnabled") private var video = true
  var body: some View {
    TextField("Adınız (isteğe bağlı)", text: $name)
    Toggle("Açılış videosu", isOn: $video)
  }
}
