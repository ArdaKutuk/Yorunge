import SwiftUI

struct CaptureSheet: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dismiss) var dismiss
  let day: Date
  @Binding var draft: String
  @State private var saving = false
  @State private var excluded = Set<Int>()
  @State private var allowRepeats = false
  var body: some View {
    let parsed = Result { try Board.capture(draft, on: day) }
    let rows = (try? parsed.get()) ?? []
    let duplicates = Set(
      rows.indices.filter { i in
        book.items.contains { Board.samePlan(rows[i], $0) }
          || rows[..<i].contains { Board.samePlan(rows[i], $0) }
      })
    let chosen = rows.indices.filter {
      !excluded.contains($0) && (allowRepeats || !duplicates.contains($0))
    }
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          HStack {
            Text(day.label("d MMMM yyyy")).font(.headline)
            Spacer()
            Text("Her satır bir kayıt").font(.caption)
          }
          TextEditor(text: $draft).scrollContentBackground(.hidden).padding(10)
            .frame(minHeight: 115).background(
              AppColors.sheet, in: RoundedRectangle(cornerRadius: 14)
            )
            .onChange(of: draft) { _, _ in
              excluded = []
              allowRepeats = false
            }
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))]) {
            ForEach(
              ["yarın", "09:30", "30dk", "!", "#İş", "not:", "gelen:", "etkinlik:"], id: \.self
            ) { tag in
              Button(tag) {
                let last =
                  draft.lastIndex(of: "\n").map { draft.index(after: $0) } ?? draft.startIndex
                draft.insert(contentsOf: tag + " ", at: last)
              }.buttonStyle(BoardButton()).help("Son satırın başına ekle")
            }
          }
          Text("Örnek  •  yarın 09:30 30dk ! #İş Sunumu hazırla").font(.caption).foregroundStyle(
            AppColors.muted)
          if !duplicates.isEmpty {
            Toggle(
              "Yinelenen kayıtları da ekle (" + String(duplicates.count) + ")", isOn: $allowRepeats)
          }
          if case .failure(let error) = parsed {
            Text(error.localizedDescription).foregroundStyle(AppColors.orange)
          }
          ForEach(rows.indices, id: \.self) { i in
            let x = rows[i]
            let skip = duplicates.contains(i) && !allowRepeats
            let collision =
              x.start != nil && !x.allDay && x.kind != .note
              && (book.day(x.start!).contains {
                !$0.allDay && $0.open && Schedule.overlap(x, $0, gap: 0)
              }
                || rows.indices.contains { j in
                  j != i && chosen.contains(j) && rows[j].kind != .note && !rows[j].allDay
                    && Schedule.overlap(x, rows[j], gap: 0)
                })
            Button {
              if !excluded.insert(i).inserted { excluded.remove(i) }
            } label: {
              HStack {
                Image(systemName: chosen.contains(i) ? "checkmark.circle.fill" : "circle")
                  .foregroundStyle(AppColors.accent)
                VStack(alignment: .leading, spacing: 4) {
                  Text((x.priority == 5 ? "★ " : "") + x.title).font(.headline)
                  Text(detail(x)).font(.caption).foregroundStyle(AppColors.muted)
                  if skip || collision {
                    Text(skip ? "Yinelenen kayıt" : "Saat çakışması").font(.caption.bold())
                      .foregroundStyle(AppColors.orange)
                  }
                }
              }.paper(padding: 12)
            }.buttonStyle(.plain).disabled(skip)
          }
        }.padding(18)
      }.background(BoardBackdrop()).navigationTitle("Aklımdakiler")
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Kapat") { dismiss() }.disabled(saving)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Ekle (" + String(chosen.count) + ")") {
              saving = true
              let remaining = draft.split(whereSeparator: \.isNewline).map {
                $0.trimmingCharacters(in: .whitespaces)
              }.filter { !$0.isEmpty }.enumerated().filter { !chosen.contains($0.offset) }.map(
                \.element
              ).joined(separator: "\n")
              book.save(chosen.map { rows[$0] }, onFailure: { saving = false }) {
                draft = remaining
                dismiss()
              }
            }.disabled(chosen.isEmpty || saving).keyboardShortcut(.return, modifiers: .command)
          }
        }
    }.disabled(saving).modifier(Issue()).interactiveDismissDisabled(saving)
      #if os(macOS)
        .frame(minWidth: 520, idealWidth: 580, minHeight: 510, idealHeight: 610)
      #endif
  }
  func detail(_ x: Entry) -> String {
    let when =
      x.start.map { $0.label("d MMM") + (x.allDay ? " · Tüm gün" : " · " + $0.clock) }
      ?? "Gelen kutusu"
    return [x.kind.rawValue, when, x.estimate > 0 ? String(x.estimate) + " dk" : "", x.category]
      .filter { !$0.isEmpty }.joined(separator: " · ")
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
