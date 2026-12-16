import SwiftUI

struct MoneyFields: View {
  @EnvironmentObject var book: BookModel
  @Binding var e: Entry
  var info: Binding<Money> { Binding(get: { e.money ?? Money() }, set: { e.money = $0 }) }
  func account(_ name: String, _ value: Binding<UUID?>, _ kind: Kind = .account) -> some View {
    Picker(name, selection: value) {
      Text("Seçin").tag(UUID?.none)
      ForEach(
        book.items.filter {
          $0.kind == kind && $0.money?.currency == info.wrappedValue.currency
            && ($0.money?.archived == false || $0.id == value.wrappedValue)
        }
      ) { x in Text(x.title).tag(Optional(x.id)) }
    }
  }
  var body: some View {
    Section("Finans") {
      Picker("Para birimi", selection: info.currency) {
        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      TextField(
        e.kind == .account ? "Açılış bakiyesi" : "Tutar", value: info.amount,
        format: .number.precision(.fractionLength(0...8)))
      if e.kind == .account {
        Picker("Hesap türü", selection: info.type) {
          ForEach(AccountType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        TextField("Banka veya kurum", text: $e["institution"])
        TextField("Hesap rengi", text: $e["color"])
        if [.card, .debt, .due].contains(info.wrappedValue.type) {
          Text(
            "Ödeme vadesi için son tarih alanını kullanın. Faiz ve ücretleri ayrı gider olarak kaydedin."
          )
        }
        if info.wrappedValue.type == .card {
          TextField("Kart limiti", value: info.limit, format: .number)
        }
        Toggle("Toplama kat", isOn: info.included)
        Toggle("Arşivle", isOn: info.archived)
      } else if e.kind == .rate {
        TextField("Karşı para birimi", text: $e["quote"])
        TextField("Kaynak", text: $e["provider"])
      } else {
        if e.kind == .movement {
          Picker("İşlem", selection: info.action) {
            ForEach(Action.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }.onChange(of: info.wrappedValue.action) { old, new in
            if e.title == old.rawValue { e.title = new.rawValue }
          }
          TextField("Kategori", text: $e.category)
        }
        account("Hesap", info.account)
        if e.kind == .movement && info.wrappedValue.action.paired {
          account("Diğer hesap", info.other)
        }
        if [.save, .withdraw].contains(info.wrappedValue.action) {
          account("Birikim hedefi", info.goal, .goal)
        }
        if e.kind == .statement {
          Text(
            "Hesap kesim tarihini başlangıç, ödeme vadesini son tarih olarak girin. Ekstre bakiyeyi değiştirmez."
          )
          TextField("Asgari ödeme", value: info.minimum, format: .number)
        }
        if e.kind == .movement && info.wrappedValue.action == .purchase && e.revision == 0 {
          TextField("Taksit sayısı", text: $e["parts"])
          if !e["parts"].isEmpty {
            account("Ödeme hesabı", info.other)
            Text("İlk ödeme için son tarih seçin.")
            Picker("Ödeme aralığı", selection: $e["cadence"]) {
              Text("Aylık").tag("")
              Text("Haftalık").tag("week")
              Text("İki haftada bir").tag("fortnight")
            }
          }
        }
      }
    }
  }
}
struct FinanceSummary: View {
  @EnvironmentObject var book: BookModel
  @AppStorage("currency") var currency = Currency.TRY
  var body: some View {
    let c = Calendar.book
    let now = Date()
    let b = Balance(
      book.items, currency, now: now,
      through: c.dateInterval(of: .month, for: now)!.end.addingTimeInterval(-1))
    Section {
      if !book.snapshot.conflicts.isEmpty {
        Text("Finans kayıtlarını uzlaştırın.").foregroundStyle(.red)
      } else if b.accounts.isEmpty {
        Text("Hesap eklenmedi.")
      } else if book.masked {
        Text("Tutarlar gizli")
      } else {
        totals(b)
        ForEach(book.items.filter { $0.kind == .goal && $0.money?.currency == currency }) { x in
          let current = b.allocations[x.id, default: 0]
          let target = x.money!.amount
          Text(
            x.title + " · " + currency.format(current) + " · Kalan "
              + currency.format(target - current))
          ProgressView(
            value: min(1, max(0, NSDecimalNumber(decimal: current / target).doubleValue)))
        }
      }
    } header: {
      HStack {
        Text("Finans · " + currency.rawValue)
        Spacer()
        Button {
          book.hidden.toggle()
        } label: {
          Image(systemName: book.masked ? "eye.slash" : "eye")
        }.accessibilityLabel("Tutarları göster veya gizle")
      }
    }
  }
  func totals(_ b: Balance) -> some View {
    let lines: [(String, Decimal)] = [
      ("Nakit", b.cash), ("Varlıklar", b.assets), ("Borç", b.debt), ("Net", b.assets - b.debt),
      ("Alacak", b.receivable), ("Ayın geliri", b.income), ("Ayın gideri", b.spent),
      ("Nakit akışı", b.flow), ("Bugünkü gider", b.today), ("Beklenen giriş", b.expected),
      ("Bekleyen ödeme", b.outgoing), ("Ay sonu tahmini", b.forecast.last?.balance ?? b.cash),
    ]
    return ForEach(lines, id: \.0) { pair in AppComponents.metric(pair.0, currency.format(pair.1)) }
  }
}
struct Finance: View {
  @EnvironmentObject var book: BookModel
  @AppStorage("currency") var currency = Currency.TRY
  @State var start = Date()
  @State var end = Calendar.book.day(.now, 7)
  @State var range = 1
  let c = Calendar.book
  var body: some View {
    if book.protected {
      Button("Finans kilidini aç") { book.authenticate { book.financeOpen = true } }
    } else if !book.snapshot.conflicts.isEmpty && book.hidden {
      Button("Uzlaştırma için tutarları göster") { book.hidden = false }
    } else if !book.snapshot.conflicts.isEmpty {
      List {
        Text("Aynı kaydın farklı sürümleri var. Kullanılacak sürümü seçin.")
        ForEach(Array(book.snapshot.conflicts.keys), id: \.self) { id in
          let rows = book.snapshot.conflicts[id] ?? []
          ForEach(rows.indices, id: \.self) { i in
            let x = rows[i]
            Button(
              x.title + " · " + (x.money.map { $0.currency.format($0.amount) } ?? "") + " · "
                + x.updated.clock + " " + x.notes
            ) { book.save([x]) }
          }
        }
      }
    } else {
      content
    }
  }
  var content: some View {
    let b = Balance(book.items, currency, through: c.day(end, 1).addingTimeInterval(-1))
    return List {
      JournalHeading(page: .finance).listRowSeparator(.hidden)
      Picker("Para birimi", selection: $currency) {
        ForEach(Currency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }.pickerStyle(.segmented)
      if b.accounts.isEmpty {
        VStack(alignment: .leading, spacing: 14) {
          Image(systemName: "wallet.pass").font(.system(size: 28)).foregroundStyle(AppColors.accent)
          Text("İlk hesabını ekle").font(AppTypography.heading(22)).foregroundStyle(AppColors.ink)
          Text(currency.rawValue + " bakiyeni ve açılış tarihini girerek başlayabilirsin.")
            .foregroundStyle(AppColors.muted)
          Button("Hesap ekle") { book.new(.account) }.buttonStyle(JournalAction())
        }.paper().listRowSeparator(.hidden)
      } else {
        AddMenu(kinds: [.account, .movement, .statement, .goal, .rate])
      }
      if !b.accounts.isEmpty { FinanceSummary() }
      if !book.hidden && !b.accounts.isEmpty {
        Section("Hesaplar") {
          ForEach(book.items.filter { b.accounts[$0.id] != nil }) { x in
            let value = b.balances[x.id, default: 0]
            Button {
              book.edit = x
            } label: {
              AppComponents.metric(x.title, currency.format(value))
            }
            NavigationLink("Hareketler ve mutabakat") { AccountDetail(account: x) }
            if let m = x.money, m.type == .card {
              Text("Kullanılabilir limit " + currency.format(m.limit - value))
            }
          }
        }
        forecast(b)
        Section("Tekrarlı ödeme ve gelirleri onayla") {
          let series = book.items.filter {
            $0.kind == .movement && $0.rule != nil && $0.money?.currency == currency
          }
          ForEach(Schedule.expand(series, c.day(.now, -365), c.day(.now, 31))) { x in
            Button((x.date?.short ?? "") + " · " + x.title) { book.edit = x }
          }
        }
        Section("Hareketler ve diğer kayıtlar") {
          ForEach(
            book.items.reversed().filter {
              $0.kind.finance && $0.kind != .account && $0.money?.currency == currency
            }
          ) { x in
            HStack {
              ItemRow(e: x)
              Text(currency.format(x.money!.amount))
            }
          }
        }
      }
    }
  }
  func forecast(_ b: Balance) -> some View {
    Section("Nakit tahmini") {
      Picker("Aralık", selection: $range) {
        ForEach(
          Array(["Bugün", "7 gün", "Bu ay", "Gelecek ay", "3 ay", "Özel"].enumerated()),
          id: \.offset
        ) { i, label in Text(label).tag(i) }
      }.onChange(of: range) { _, i in
        let month = c.dateInterval(of: .month, for: Date())!.end
        start = i == 3 ? month : .now
        end =
          [
            Date(), c.day(.now, 7), c.day(month, -1),
            c.day(c.date(byAdding: .month, value: 1, to: month)!, -1),
            c.date(byAdding: .month, value: 3, to: .now)!, end,
          ][i]
      }
      DatePicker("Başlangıç", selection: $start, displayedComponents: .date)
      DatePicker("Bitiş", selection: $end, in: c.day(.now)..., displayedComponents: .date)
      ForEach(b.forecast.filter { ($0.entry.start ?? .now) >= c.day(start) }) { row in
        Button {
          book.edit = row.entry
        } label: {
          VStack(alignment: .leading) {
            Text(
              (row.entry.start?.short ?? "") + " · " + row.entry.title + " · "
                + row.entry.status.rawValue)
            Text(
              (row.entry.money?.account.flatMap { book.snapshot.rows[$0]?.title } ?? "") + " · "
                + (row.change > 0 ? "+" : "") + currency.format(row.change) + " → "
                + currency.format(row.balance)
            ).foregroundStyle(row.balance < 0 ? Color.red : .primary)
          }
        }
      }
      AppComponents.metric("Tahmini kapanış", currency.format(b.forecast.last?.balance ?? b.cash))
    }
  }
}

struct AccountDetail: View {
  @EnvironmentObject var book: BookModel
  let account: Entry
  @State var verified: Decimal?
  var body: some View {
    if book.masked {
      Text("Tutarlar gizli")
    } else if let m = account.money {
      let balance = Balance(book.items, m.currency, through: Date()).balances[
        account.id, default: 0]
      let items = book.items.filter {
        $0.money?.account == account.id || $0.money?.other == account.id
      }
      List {
        Section("Mutabakat") {
          AppComponents.metric("Hesaplanan", m.currency.format(balance))
          TextField("Doğrulanmış bakiye", value: $verified, format: .number)
          if let verified, verified != balance {
            let delta = verified - balance
            Button("Düzeltme kaydı oluştur · " + m.currency.format(delta)) {
              var e = Entry(
                kind: .movement, title: "Bakiye düzeltmesi", start: Date(), status: .done)
              e.money = Money(
                currency: m.currency, action: .adjust, amount: delta, account: account.id)
              e.notes =
                "Önceki " + m.currency.format(balance) + " · Doğrulanan "
                + m.currency.format(verified)
              book.edit = e
            }
          }
        }
        Section("Bekleyen hareketler") {
          ForEach(items.filter { $0.open }) { e in
            ItemRow(e: e)
            Text(m.currency.format(e.money!.amount))
          }
        }
        Section("Geçmiş") {
          ForEach(items.reversed().filter { $0.done }) { e in
            ItemRow(e: e)
            Text(m.currency.format(e.money!.amount))
          }
        }
      }.navigationTitle(account.title)
    }
  }
}
