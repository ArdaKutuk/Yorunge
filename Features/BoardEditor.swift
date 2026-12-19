import SwiftUI

struct CaptureSheet: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dismiss) var dismiss
  let day: Date
  @Binding var draft: String
  @State private var saving = false
  var body: some View {
    let parsed = Result { try Board.capture(draft, on: day) }
    NavigationStack {
      Form {
        Section("Her satır bir görev · " + day.label("d MMMM yyyy")) {
          TextEditor(text: $draft).frame(minHeight: 90)
          Text("Saat yazmadığın satırlar tüm güne eklenir.").font(.caption).foregroundStyle(
            .secondary)
        }
        Section("Önizleme") {
          switch parsed {
          case .success(let tasks):
            ForEach(tasks) { task in
              LabeledContent(task.title, value: task.allDay ? "Tüm gün" : task.start?.clock ?? "")
            }
          case .failure(let error): Text(error.localizedDescription).foregroundStyle(.secondary)
          }
        }
      }.formStyle(.grouped).navigationTitle("Aklımdakiler")
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Planıma ekle") {
              guard case .success(let tasks) = parsed else { return }
              saving = true
              book.save(tasks, onFailure: { saving = false }) {
                draft = ""
                dismiss()
              }
            }.disabled((try? parsed.get()) == nil || saving)
          }
        }
    }.modifier(Issue()).interactiveDismissDisabled(saving)
      #if os(macOS)
        .frame(width: 480, height: 430)
      #endif
  }
}

struct BoardEditor: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dismiss) var dismiss
  @State var entry: Entry
  var area: Int? = nil
  @State private var saving = false
  @State private var newHabit = ""
  var profile: Bool { entry["board"] == "profile" }
  var annual: Bool { entry["board"].hasPrefix("year.") }
  var valid: Bool {
    !profile
      || entry.checks.allSatisfy {
        !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      }
  }
  var body: some View {
    NavigationStack {
      Form {
        if profile {
          Section("Günlük hedefler") {
            target("water", "Su", "bardak", 1...40)
            target("sleep", "Uyku", "sa", 1...48)
            target("pages", "Okuma", "sayfa", 1...1000)
            target("focus", "Odak", "dk", 5...1440, 5)
          }
          Section("Alışkanlıklar") {
            ForEach($entry.checks) { $habit in
              HStack {
                TextField("Alışkanlık", text: $habit.title)
                Button(habit.done ? "Göster" : "Gizle") { habit.done.toggle() }
                  .buttonStyle(.borderless)
              }
            }
            HStack {
              TextField("Yeni alışkanlık", text: $newHabit).onSubmit(addHabit)
              Button("Ekle", action: addHabit).disabled(
                newHabit.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text("Gizlenen alışkanlıkların geçmişi saklanır.").font(.caption).foregroundStyle(
              .secondary)
          }
        } else if annual {
          Section("Yılın odağı") {
            TextField("Bu yıl nasıl biri olmak istiyorum?", text: $entry.notes, axis: .vertical)
          }
          ForEach(Board.areas.indices.filter { area == nil || $0 == area }, id: \.self) { i in
            Section(Board.areas[i]) {
              TextField("Hedefim", text: $entry["goal\(i)"])
              TextField("İlk adım", text: $entry["step\(i)"])
              Picker("İlerleme", selection: $entry["habit\(i)"]) {
                Text("Elle güncelle").tag("")
                ForEach(book.profile.checks) { habit in
                  Text(habit.title + (habit.done ? " · gizli" : "")).tag(habit.id.uuidString)
                }
              }.onChange(of: entry["habit\(i)"]) { _, _ in
                if entry.count("days\(i)") == 0 { entry["days\(i)"] = "100" }
              }
              if entry["habit\(i)"].isEmpty {
                HStack {
                  Slider(
                    value: Binding(
                      get: { Double(entry.count("progress\(i)")) },
                      set: { entry["progress\(i)"] = String(Int($0)) }), in: 0...100, step: 5
                  )
                  .accessibilityLabel("İlerleme")
                  Text("%\(entry.count("progress\(i)"))").monospacedDigit().frame(width: 50)
                }
              } else {
                target("days\(i)", "Yıllık hedef", "gün", 1...366)
                Text("İşaretlediğin her gün ilerlemene eklenir.").font(.caption)
              }
            }
          }
        } else {
          Section("Günde bir satır") {
            TextField("Bugünden ne hatırlamak istersin?", text: $entry.notes, axis: .vertical)
              .lineLimit(3...8)
          }
        }
      }.formStyle(.grouped).navigationTitle(entry.title)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Kaydet") {
              addHabit()
              saving = true
              book.save([entry], onFailure: { saving = false }) { dismiss() }
            }.disabled(!valid || saving)
          }
        }
    }.modifier(Issue()).interactiveDismissDisabled(saving)
      #if os(macOS)
        .frame(width: 500, height: annual || profile ? 545 : 250)
      #endif
  }
  func addHabit() {
    let title = newHabit.trimmingCharacters(in: .whitespacesAndNewlines)
    if profile && !title.isEmpty {
      entry.checks.append(Check(title: title))
      newHabit = ""
    }
  }
  func target(
    _ field: String, _ name: String, _ unit: String, _ range: ClosedRange<Int>, _ step: Int = 1
  ) -> some View {
    let n = entry.count(field)
    let value = field == "sleep" ? "\(n/2)" + (n % 2 == 1 ? ",5" : "") : "\(n)"
    return Stepper(
      name + " · " + value + " " + unit,
      value: Binding(get: { entry.count(field) }, set: { entry[field] = String($0) }), in: range,
      step: step)
  }
}
