import SwiftUI

struct DailyTrackers: View {
  @EnvironmentObject var book: BookModel
  let day: Date
  let log: Entry
  let compact: Bool
  @State private var settings: Entry?
  @State private var all = false
  var future: Bool { day > Calendar.book.day(.now) }
  var profile: Entry { book.profile }
  var body: some View {
    let layout =
      compact ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    VStack(spacing: 12) {
      if future {
        Text("Günlük takip seçilen gün açılır.").font(.caption).foregroundStyle(AppColors.muted)
      }
      layout {
        water
        sleep
        focus
      }.fixedSize(horizontal: false, vertical: true)
      layout {
        habits
        reading
        checkIn
      }.fixedSize(horizontal: false, vertical: true)
    }.sheet(item: $settings) { entry in BoardEditor(entry: entry) }
  }
  func step(_ label: String, _ field: String, _ delta: Int, _ limit: Int, _ title: String)
    -> some View
  {
    let disabled = future || (delta < 0 ? log.count(field) <= 0 : log.count(field) >= limit)
    return Button(label) {
      book.updateJournal(log) { Board.change(&$0, field, by: delta, maximum: limit) }
    }.buttonStyle(BoardButton(primary: delta > 0)).disabled(disabled).opacity(disabled ? 0.5 : 1)
      .accessibilityLabel(title)
  }
  var water: some View {
    let n = log.count("water")
    let goal = max(1, profile.count("water"))
    return BoardTile("Su", "drop.fill") {
      HStack(spacing: 14) {
        ZStack(alignment: .bottom) {
          RoundedRectangle(cornerRadius: 8).fill(AppColors.chip)
          LinearGradient(
            colors: [AppColors.accent, AppColors.binding], startPoint: .top, endPoint: .bottom
          )
          .frame(height: 67 * min(1, CGFloat(n) / CGFloat(goal)))
          VStack(alignment: .leading, spacing: 9) {
            ForEach(0..<5, id: \.self) { _ in
              Capsule().fill(AppColors.ink.opacity(0.6)).frame(width: 7, height: 1)
            }
          }.padding(.bottom, 13).padding(.trailing, 22)
        }.frame(width: 41, height: 67).clipShape(RoundedRectangle(cornerRadius: 8))
          .overlay {
            RoundedRectangle(cornerRadius: 8).strokeBorder(AppColors.muted, lineWidth: 1.5)
          }
        VStack(alignment: .leading, spacing: 2) {
          HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("\(n)").font(.impact(34))
            Text("/ \(goal)").foregroundStyle(AppColors.muted)
          }
          Text("\(n*250) ml").font(.caption.monospacedDigit()).foregroundStyle(AppColors.muted)
        }
      }
      HStack(spacing: 5) {
        step("−", "water", -1, 80, "Bir bardak çıkar")
        step("+ 1", "water", 1, 80, "Bir bardak ekle")
        step("+ 2", "water", 2, 80, "İki bardak ekle")
      }
    }
  }
  func hours(_ n: Int) -> String { "\(n/2)" + (n % 2 == 1 ? ",5" : "") }
  var sleep: some View {
    let n = log.count("sleep")
    let goal = max(1, profile.count("sleep"))
    let week = Board.week(day)
    return BoardTile("Uyku", "moon.stars.fill", hours(goal) + " sa hedef") {
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(log["sleep"].isEmpty ? "–" : hours(n)).font(.impact(30))
        Text("sa").font(.caption).foregroundStyle(AppColors.muted)
        Spacer(minLength: 0)
        step("−", "sleep", -1, 48, "Yarım saat çıkar")
        step("+", "sleep", 1, 48, "Yarım saat ekle")
      }
      HStack(alignment: .bottom, spacing: 5) {
        ForEach(week, id: \.self) { d in
          let value = book.journal[Board.key(d)]?.count("sleep") ?? 0
          VStack(spacing: 4) {
            Capsule().fill(AppColors.chip).frame(width: 9, height: 34)
              .overlay(alignment: .bottom) {
                Capsule().fill(d == day ? AppColors.lime : AppColors.muted)
                  .frame(width: 9, height: 34 * min(1, CGFloat(value) / CGFloat(max(20, goal))))
              }
            Text(d.label("EEEEE")).font(.system(size: 10, weight: .medium))
          }.frame(maxWidth: .infinity).foregroundStyle(d == day ? AppColors.lime : AppColors.muted)
            .help(d.label("EEEE") + (value == 0 ? "" : " · " + hours(value) + " sa"))
        }
      }
      Button("Hedefi kaydet · \(hours(goal)) sa") {
        book.updateJournal(log) { $0["sleep"] = String(goal) }
      }
      .font(.caption).buttonStyle(.plain).foregroundStyle(AppColors.accent).disabled(future)
    }
  }
  var focus: some View {
    TimelineView(.periodic(from: .now, by: 60)) { time in
      let goal = max(1, profile.count("focus"))
      let minutes = FocusClock.total(
        book.items.filter { $0.kind == .focus && $0["phase"] != "Mola" }, day,
        Calendar.book.day(day, 1), time.date)
      BoardTile("Odak", "timer", "\(goal) dk hedef") {
        HStack(spacing: 10) {
          ZStack {
            BoardRing(value: minutes, maximum: goal)
            Text("\(minutes)").font(.impact(22)).lineLimit(1).minimumScaleFactor(0.6).padding(7)
          }.frame(width: 60, height: 60)
          Text("dk").foregroundStyle(AppColors.muted)
        }.frame(minHeight: 67)
        Button(book.session == nil ? "Odaklan ↗" : "Sayaca dön ↗") { book.page = .focus }
          .buttonStyle(BoardButton(primary: true))
      }
    }
  }
  var habits: some View {
    let active = profile.checks.filter { !$0.done }
    return BoardTile("Alışkanlıklar", "checkmark.circle") {
      ForEach(active.prefix(all ? active.count : 4)) { h in
        let done = log[h.id.uuidString] == "1"
        Button {
          book.updateJournal(log) { e in e[h.id.uuidString] = e[h.id.uuidString] == "1" ? "" : "1" }
        } label: {
          HStack(spacing: 6) {
            RoundMark(done: done)
            Text(h.title).font(.system(size: 12, weight: .medium)).lineLimit(2).strikethrough(done)
            Spacer(minLength: 0)
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(future).accessibilityValue(done ? "Tamamlandı" : "Açık")
      }
      HStack {
        Button("Düzenle") { settings = profile }
        if active.count > 4 { Button(all ? "Daralt" : "Tümü (\(active.count))") { all.toggle() } }
      }.buttonStyle(.plain).font(.caption).foregroundStyle(AppColors.accent)
    }
  }
  var reading: some View {
    let n = log.count("pages")
    let goal = max(1, profile.count("pages"))
    let week = Board.week(day).reduce(0) { $0 + (book.journal[Board.key($1)]?.count("pages") ?? 0) }
    return BoardTile("Okuma", "book.fill") {
      HStack(alignment: .firstTextBaseline, spacing: 5) {
        Text("\(n)").font(.impact(38))
        Text("/ \(goal) sayfa").font(.callout).foregroundStyle(AppColors.muted)
      }
      ThinBar(value: n, maximum: goal)
      Text("Hafta toplamı · \(week)").font(.caption).foregroundStyle(AppColors.muted)
      Spacer(minLength: 0)
      HStack(spacing: 4) {
        step("−", "pages", -1, 10000, "Bir sayfa çıkar")
        step("+1", "pages", 1, 10000, "Bir sayfa ekle")
        step("+10", "pages", 10, 10000, "On sayfa ekle")
      }
    }
  }
  var checkIn: some View {
    BoardTile("Nasılım?", "heart.fill", highlight: true) {
      rating("Ruh hâli", "mood", ["cloud.rain", "cloud", "cloud.sun", "sun.max", "sparkles"])
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
        ForEach(["Sakin", "Huzurlu", "Gergin", "Sinirli", "Mutlu", "Yorgun"], id: \.self) {
          emotion in
          let on = log["emotion"] == emotion
          Button {
            book.updateJournal(log) { $0["emotion"] = $0["emotion"] == emotion ? "" : emotion }
          } label: {
            Text(emotion).font(.system(size: 11, weight: .semibold)).lineLimit(1)
              .minimumScaleFactor(0.75)
              .frame(maxWidth: .infinity, minHeight: 24).foregroundStyle(
                on ? AppColors.canvas : AppColors.ink
              )
              .background(on ? AppColors.lime : AppColors.chip, in: Capsule())
          }.buttonStyle(.plain).disabled(future).accessibilityAddTraits(on ? .isSelected : [])
        }
      }
      rating(
        "Enerji", "energy",
        [
          "battery.0percent", "battery.25percent", "battery.50percent", "battery.75percent",
          "battery.100percent",
        ])
    }
  }
  func rating(_ title: String, _ field: String, _ icons: [String]) -> some View {
    let n = log.count(field)
    let names =
      field == "energy"
      ? ["Çok düşük", "Düşük", "Orta", "Yüksek", "Çok yüksek"]
      : ["Çok kötü", "Kötü", "Normal", "İyi", "Çok iyi"]
    return VStack(alignment: .leading, spacing: 7) {
      HStack {
        Text(title).font(.system(size: 12, weight: .medium))
        Spacer(minLength: 0)
        if (1...5).contains(n) {
          Text(names[n - 1]).font(.caption).foregroundStyle(AppColors.accent)
        }
      }
      HStack(spacing: 3) {
        ForEach(0..<5, id: \.self) { i in
          let on = i + 1 == n
          Button {
            book.updateJournal(log) { $0[field] = $0.count(field) == i + 1 ? "" : String(i + 1) }
          } label: {
            Image(systemName: icons[i]).font(.system(size: 12, weight: .medium))
              .frame(maxWidth: .infinity, minHeight: 32).foregroundStyle(
                on ? AppColors.canvas : AppColors.ink
              )
              .background(
                on ? AppColors.lime : AppColors.chip, in: RoundedRectangle(cornerRadius: 8))
          }.buttonStyle(.plain).disabled(future).accessibilityLabel(title + " · " + names[i])
            .accessibilityAddTraits(on ? .isSelected : []).help(names[i])
        }
      }
    }
  }
}
struct StreakTile: View {
  @EnvironmentObject var book: BookModel
  let day: Date
  var body: some View {
    let end = min(day, Calendar.book.day(.now))
    let active = book.profile.checks.filter { !$0.done }
    BoardTile("Seriler", "flame.fill", "Son 7 gün") {
      ForEach(active.prefix(4)) { h in
        let count = Board.streak(h.id, through: end, records: book.journal)
        HStack(spacing: 6) {
          Text(h.title).lineLimit(1)
          Spacer(minLength: 0)
          HStack(spacing: 4) {
            ForEach(-6...0, id: \.self) { offset in
              let key = Board.key(Calendar.book.day(end, offset))
              let marked = book.journal[key]?[h.id.uuidString] == "1"
              Circle().fill(marked ? AppColors.lime : AppColors.chip).frame(width: 8, height: 8)
            }
          }
          Text("\(count) gün").font(.caption.bold()).foregroundStyle(AppColors.accent).frame(
            minWidth: 41, alignment: .trailing)
        }.font(.callout)
      }
      if active.isEmpty { Text("Seri başlatmak için bir alışkanlık ekle.") }
    }
  }
}
