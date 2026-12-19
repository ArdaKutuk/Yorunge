import SwiftUI

struct ItemRow: View {
  @State private var expanded = false
  @EnvironmentObject var book: BookModel
  var e: Entry
  var now = Date()
  var showDate = true
  var active: Bool { (e.date ?? .distantFuture) <= now && (e.finish ?? .distantPast) > now }
  var timeline: some View {
    let tone = AppColors.color(e, book.items)
    let live = active && e.open
    return HStack(alignment: .center, spacing: 10) {
      VStack(alignment: .trailing, spacing: 5) {
        Text(e.allDay ? "Tüm gün" : e.date?.clock ?? "").font(
          .system(.callout, design: .rounded).weight(.semibold))
        if !e.allDay, let end = e.end {
          Text(end.clock).font(.caption).foregroundStyle(AppColors.muted)
        }
      }.monospacedDigit().frame(minWidth: 44, alignment: .trailing)
      ZStack {
        Rectangle().fill(AppColors.rule).frame(width: 1)
        Circle().fill(tone).frame(width: 9, height: 9).overlay {
          Circle().stroke(AppColors.sheet, lineWidth: 2)
        }
      }.frame(width: 10)
      HStack(spacing: 9) {
        Button {
          book.edit = e
        } label: {
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
              Image(
                systemName: Page.module(e)?.icon
                  ?? (e.category == "Sosyal" ? "person.2" : "calendar"))
              Text(e.category.isEmpty ? e.kind.rawValue : e.category).fontWeight(.semibold)
              if live {
                Text("· \(max(1,Int((e.finish ?? now).timeIntervalSince(now)/60))) dk kaldı")
              }
            }.font(.caption).foregroundStyle(tone)
            Text(e.title).font(.system(.body, design: .default).weight(.semibold))
              .foregroundStyle(e.late(now) ? Color.red : AppColors.ink).strikethrough(e.done)
            if e.status != .planned || e.late(now) || !e["place"].isEmpty {
              Text(
                [e.late(now) ? "Gecikti" : e.status.rawValue, e["place"]].filter { !$0.isEmpty }
                  .joined(separator: " · ")
              ).font(.caption).foregroundStyle(AppColors.muted)
            }
          }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
        if let url = URL(string: e.link), ["https", "http"].contains(url.scheme) {
          Link(destination: url) {
            Image(systemName: "arrow.up.right").foregroundStyle(tone).padding(3)
          }.accessibilityLabel("Kaynağı aç")
        }
        if e.kind.scored {
          Button {
            book.mark(e, e.done ? .planned : .done)
          } label: {
            Image(systemName: e.done ? AppIcons.check : "circle").font(.system(size: 20))
              .foregroundStyle(e.done ? Color.green : tone)
          }.buttonStyle(.plain).accessibilityLabel(e.done ? "Yeniden aç" : "Tamamla")
        }
      }.padding(.horizontal, 14).padding(.vertical, 13)
        .background(AppColors.paper(for: e), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
          if live { RoundedRectangle(cornerRadius: 12).strokeBorder(tone, lineWidth: 1.5) }
        }
    }.fixedSize(horizontal: false, vertical: true)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        if !showDate {
          timeline
        } else {
          HStack(spacing: AppSpacing.normal) {
            if e.kind.scored || [.chapter, .requirement, .set].contains(e.kind) {
              Button {
                book.mark(e, e.done ? .planned : .done)
              } label: {
                Image(systemName: e.done ? AppIcons.check : "circle").foregroundStyle(
                  e.done ? Color.green : .secondary)
              }.buttonStyle(.plain).accessibilityLabel(e.done ? "Yeniden aç" : "Tamamla")
            }
            RoundedRectangle(cornerRadius: 2).fill(AppColors.color(e, book.items)).frame(
              width: 4, height: 36)
            Button {
              book.edit = e
            } label: {
              VStack(alignment: .leading, spacing: 3) {
                if let d = e.date, e.kind.scheduled || e.kind.finance || e.kind == .focus {
                  Text(
                    (showDate ? d.short + "  " : "")
                      + (e.allDay ? "Tüm gün" : d.clock + (e.end.map { " – " + $0.clock } ?? ""))
                  ).font(AppTypography.time)
                }
                Text(e.title).fontWeight(active ? .bold : .semibold).foregroundStyle(
                  e.late(now) ? Color.red : AppColors.ink)
                Text(
                  [
                    e.category.isEmpty ? e.kind.rawValue : e.category,
                    e.late(now) ? "Gecikti" : e.status.rawValue,
                    active
                      ? "\(Int((e.finish ?? now).timeIntervalSince(now)/60)) dk kaldı" : e["place"],
                  ].filter { !$0.isEmpty }.joined(separator: " · ")
                ).font(.caption).foregroundStyle(.secondary)
              }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            #if os(macOS)
              if e.source == "apple-mail", let url = URL(string: e.link), url.scheme == "message" {
                Link(destination: url) { Image(systemName: "envelope.open") }.help(
                  "Apple Mail’de aç"
                ).accessibilityLabel("Apple Mail’de aç")
              }
            #endif
            if let url = URL(string: e.link), ["https", "http"].contains(url.scheme) {
              Link(destination: url) { Image(systemName: "arrow.up.right.square") }
                .accessibilityLabel(
                  "Kaynağı aç")
            }
          }
        }
        Button {
          expanded.toggle()
        } label: {
          Image(systemName: expanded ? "chevron.up" : "chevron.down")
            .font(.caption.bold()).frame(width: 26, height: 30).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(expanded ? "İşlemleri gizle" : "Kayıt işlemleri")
      }
      if expanded {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120))], spacing: 8) {
          actions
        }.buttonStyle(.bordered)
      }
    }.padding(.vertical, showDate ? 5 : 3).opacity(e.excluded ? 0.8 : 1)
      .listRowBackground(active ? Color.accentColor.opacity(0.12) : nil)
      .swipeActions {
        if e.id != UUID.stable("quick") {
          Button("Çöpe taşı", role: .destructive) { book.remove(e) }
        }
      }
      .draggable(e.id.uuidString)
  }
  @ViewBuilder var actions: some View {
    Button("Düzenle") { book.edit = e }
    if let module = Page.module(e), book.isVisible(module) {
      Button(module.rawValue + " bölümüne git") { book.page = module }
    }
    Button("Çoğalt") {
      var copy = e
      copy.id = UUID()
      copy.revision = 0
      copy.source = "local"
      for key in [
        "series", "ek", "calendar", "export", "occurrence", "fingerprint", "finished", "parts",
      ] { copy[key] = "" }
      copy.rule = nil
      copy.status = .planned
      copy.created = Date()
      book.edit = copy
    }
    Button("Yarına ertele") {
      var x = e
      x.move(Calendar.book.dateByAddingDays(1, to: max(.now, e.date ?? .now)))
      x.status = .delayed
      book.edit = x
    }
    Button("İptal et") { book.mark(e, .cancelled) }
    if let parent = e.parent, let p = book.snapshot.rows[parent], p.deleted == nil {
      Button("Üst kaydı aç") { book.edit = p }
    }
    if e.id != UUID.stable("quick") {
      Button("Çöpe taşı", role: .destructive) { book.remove(e) }
    }
  }
}
#if os(macOS)
  private struct MailCapture: View {
    @EnvironmentObject var book: BookModel
    @State private var messages: [MailSelection] = []
    @State private var picked = Set<UUID>()
    @State private var preview = false
    @State private var saving = false
    @State private var skipped = 0
    var body: some View {
      HStack(spacing: 12) {
        Image(systemName: "envelope.open.fill").font(.title2).foregroundStyle(AppColors.accent)
        VStack(alignment: .leading, spacing: 4) {
          Text("Apple Mail").font(.headline)
          Text("Mail’de seçtiğin iletileri önizle ve göreve dönüştür.").font(.caption)
            .foregroundStyle(AppColors.muted)
        }
        Spacer()
        Button("Mail’den al") {
          do {
            let source = try MailBridge.readSelection()
            messages = MailSelection.fresh(source, in: Array(book.snapshot.rows.values))
            guard !messages.isEmpty else {
              throw Problem("Bu iletiler zaten aktarılmış. Çöp Kutusu’nu da kontrol edebilirsin.")
            }
            skipped = source.count - messages.count
            picked = Set(messages.map(\.id))
            preview = true
          } catch { book.message = error.localizedDescription }
        }.buttonStyle(BoardButton(primary: true))
      }.paper().sheet(
        isPresented: $preview,
        onDismiss: {
          messages = []
          picked = []
        }
      ) {
        VStack(alignment: .leading, spacing: 14) {
          Text("Mail’den Gelen Kutusu’na").font(.title2.bold())
          Text("Konu, gönderen ve ileti bağlantısı kaydedilir. İletinin içeriği ve ekleri alınmaz.")
            .foregroundStyle(AppColors.muted)
          if skipped > 0 { Text(String(skipped) + " yinelenen ileti atlandı.").font(.caption) }
          List(messages) { mail in
            Toggle(
              isOn: Binding(
                get: { picked.contains(mail.id) },
                set: { enabled in
                  if enabled { picked.insert(mail.id) } else { picked.remove(mail.id) }
                })
            ) {
              VStack(alignment: .leading) {
                Text(mail.subject).font(.headline)
                Text(mail.sender).font(.caption)
              }
            }
          }
          HStack {
            Button("Vazgeç") { preview = false }
            Spacer()
            Button("Görev ekle (" + String(picked.count) + ")") {
              let fresh = MailSelection.fresh(
                messages.filter { picked.contains($0.id) }, in: Array(book.snapshot.rows.values))
              guard !fresh.isEmpty else {
                preview = false
                return
              }
              saving = true
              book.save(fresh.map(\.task), onFailure: { saving = false }) {
                saving = false
                preview = false
              }
            }.buttonStyle(JournalAction()).disabled(picked.isEmpty)
          }
        }.padding(20).frame(width: 540, height: 420).disabled(saving).interactiveDismissDisabled(
          saving
        )
        .modifier(Issue())
      }
    }
  }
#endif
struct Records: View {
  var kinds: [Kind]
  var rows: [Entry]
  var body: some View {
    List {
      if kinds == [.task] {
        JournalHeading(page: .inbox).listRowSeparator(.hidden)
        #if os(macOS)
          MailCapture().listRowSeparator(.hidden)
        #endif
      }
      AddRecord(kinds: kinds)
      if rows.isEmpty { ContentUnavailableView("Henüz kayıt yok", systemImage: "tray") }
      ForEach(rows) { ItemRow(e: $0) }
    }
  }
}
struct Agenda: View {
  @EnvironmentObject var book: BookModel
  @State var mode = 1
  @AppStorage("firstHour") var firstHour = 7
  @AppStorage("lastHour") var lastHour = 24
  let c = Calendar.book
  var unit: Calendar.Component { [.day, .weekOfYear, .month][mode] }
  var body: some View {
    let span = c.dateInterval(of: unit, for: book.date)!
    let events = book.between(span.start, span.end)
    let days = (0..<(c.dateComponents([.day], from: span.start, to: span.end).day ?? 1)).map {
      c.day(span.start, $0)
    }
    VStack(spacing: 14) {
      ViewThatFits(in: .horizontal) {
        HStack {
          monthTitle
          Spacer()
          navigation
        }
        VStack(alignment: .leading, spacing: 10) {
          monthTitle
          navigation
        }
      }
      Picker("Görünüm", selection: $mode) {
        Text("Gün").tag(0)
        Text("Hafta").tag(1)
        Text("Ay").tag(2)
      }.pickerStyle(.segmented).labelsHidden()
      if mode == 2 {
        ScrollView { month(days, events).paper(padding: 10) }
      } else {
        grid(days, events).paper(padding: 8)
      }
      List { ForEach(events) { ItemRow(e: $0) } }.scrollContentBackground(.hidden).paper(padding: 4)
        .frame(
          minHeight: 114, maxHeight: mode == 2 ? .infinity : 205)
    }.padding(.horizontal, 18).padding(.vertical, 14)
  }
  var monthTitle: some View {
    Text(book.date.label("MMMM yyyy")).font(AppTypography.heading(27)).foregroundStyle(
      AppColors.ink)
  }
  var navigation: some View {
    HStack {
      Button("Önceki", systemImage: "chevron.left") {
        book.date = c.date(byAdding: unit, value: -1, to: book.date)!
      }.labelStyle(.iconOnly).buttonStyle(.plain)
      DatePicker("Tarih", selection: $book.date, displayedComponents: .date).labelsHidden()
      Button("Sonraki", systemImage: "chevron.right") {
        book.date = c.date(byAdding: unit, value: 1, to: book.date)!
      }.labelStyle(.iconOnly).buttonStyle(.plain)
      Button("Bugün") { book.date = Date() }
      RecordChooser(title: "Ekle") {
        ForEach([Kind.event, .task, .duty, .important, .vacation], id: \.self) { k in
          RecordType(k.rawValue) { book.new(k, book.date) }
        }
      }.buttonStyle(JournalAction())
    }
  }
  func month(_ days: [Date], _ rows: [Entry]) -> some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
      ForEach(0..<7, id: \.self) { i in
        Text(c.shortStandaloneWeekdaySymbols[(i + c.firstWeekday - 1) % 7]).font(.caption)
      }
      ForEach(0..<((c.component(.weekday, from: days[0]) - c.firstWeekday + 7) % 7), id: \.self) {
        _ in Color.clear.frame(height: 1)
      }
      ForEach(days, id: \.self) { d in
        let count = rows.filter { c.isDate($0.date!, inSameDayAs: d) }.count
        Button {
          book.date = d
          mode = 0
        } label: {
          VStack {
            Text(d.label("d")).font(.body.weight(.semibold))
            HStack(spacing: 3) {
              ForEach(rows.filter { c.isDate($0.date!, inSameDayAs: d) }.prefix(4)) { event in
                Circle().fill(AppColors.color(event, book.items)).frame(width: 5, height: 5)
              }
            }.frame(height: 6)
          }.frame(maxWidth: .infinity, minHeight: 43).background(
            c.isDate(d, inSameDayAs: book.date) ? AppColors.margin : .clear,
            in: RoundedRectangle(cornerRadius: 8)
          ).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(d.short + " · " + String(count) + " kayıt")
      }
    }
  }
  func grid(_ days: [Date], _ rows: [Entry]) -> some View {
    let start = min(
      firstHour, rows.compactMap { $0.date.map { c.component(.hour, from: $0) } }.min() ?? firstHour
    )
    let end = max(
      lastHour,
      rows.compactMap { $0.date.map { c.component(.hour, from: $0) + 1 } }.max() ?? lastHour)
    return GeometryReader { geometry in
      let width = max(82, (geometry.size.width - 68) / CGFloat(days.count))
      ScrollView([.horizontal, .vertical]) {
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
          Section {
            ForEach(start * 2..<end * 2, id: \.self) { i in
              HStack(alignment: .top, spacing: 2) {
                Text(String(format: "%02d:%02d", i / 2, i % 2 * 30)).font(
                  .caption.monospacedDigit()
                ).frame(width: 48)
                ForEach(days, id: \.self) { d in slot(c.at(d, i * 30), rows, width) }
              }
              Divider()
            }
          } header: {
            HStack(spacing: 2) {
              Color.clear.frame(width: 48, height: 1)
              ForEach(days, id: \.self) { d in
                Button(d.label("EEE d")) {
                  book.date = d
                  mode = 0
                }.buttonStyle(.plain).font(.callout.weight(.semibold)).foregroundStyle(
                  c.isDate(d, inSameDayAs: book.date) ? Color.white : AppColors.ink
                )
                .frame(width: width, height: 30)
                .background(
                  c.isDate(d, inSameDayAs: book.date) ? AppColors.binding : .clear,
                  in: RoundedRectangle(cornerRadius: 8))
              }
            }.padding(.vertical, 5).background(AppColors.sheet)
          }
        }
      }
    }
  }
  func slot(_ d: Date, _ rows: [Entry], _ width: CGFloat) -> some View {
    let list = rows.filter {
      ($0.date ?? .distantFuture) < d.addingTimeInterval(1800) && ($0.finish ?? .distantPast) > d
    }
    return VStack(alignment: .leading) {
      ForEach(list) { e in
        let color = AppColors.color(e, book.items)
        Button {
          book.edit = e
        } label: {
          HStack(spacing: 3) {
            Rectangle().fill(color).frame(width: 3)
            if (e.date ?? d) >= d || c.isDate(d, equalTo: c.day(d), toGranularity: .minute) {
              if e.done { Image(systemName: AppIcons.check).foregroundStyle(.green) }
              Text((e.date?.clock ?? "") + " " + e.title).lineLimit(2).font(
                .caption.weight(.medium)
              ).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
          }.frame(minHeight: 31).background(AppColors.paper(for: e)).foregroundStyle(AppColors.ink)
        }.buttonStyle(.plain).accessibilityLabel(e.title).draggable(e.id.uuidString)
      }
    }.frame(width: width, alignment: .leading).frame(minHeight: 32)
      .contentShape(Rectangle()).onTapGesture { if list.isEmpty { book.new(.event, d) } }
      .dropDestination(for: String.self) { ids, _ in
        guard var e = rows.first(where: { $0.id.uuidString == ids.first }) else { return false }
        e.move(d)
        book.edit = e
        return true
      }
  }
}
