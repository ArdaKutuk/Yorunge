import ImageIO
import SwiftUI

enum TravelTheme {
  static let navy = Color(red: 0.025, green: 0.085, blue: 0.18)
  static let ocean = Color(red: 0.035, green: 0.22, blue: 0.44)
  static let selected = Color(red: 0.04, green: 0.38, blue: 0.76)
  static let sky = Color(red: 0.49, green: 0.81, blue: 1)
}

private struct Scenery: View {
  let index: Int
  private static let photos: [CGImage] = {
    guard let url = Bundle.main.url(forResource: "Travel", withExtension: "png"),
      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let atlas = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { return [] }
    let size = CGFloat(atlas.width) / 3
    return (0..<9).compactMap { i in
      atlas.cropping(
        to: CGRect(
          x: CGFloat(i % 3) * size + 3, y: CGFloat(i / 3) * size + 3, width: size - 6,
          height: size - 6))
    }
  }()
  var body: some View {
    GeometryReader { proxy in
      if Self.photos.indices.contains(index) {
        Image(decorative: Self.photos[index], scale: 1).resizable().scaledToFill()
          .frame(width: proxy.size.width, height: proxy.size.height).clipped()
      } else {
        LinearGradient(
          colors: [TravelTheme.ocean, TravelTheme.navy], startPoint: .topLeading,
          endPoint: .bottomTrailing)
      }
    }.allowsHitTesting(false)
  }
}
extension View {
  fileprivate func glassPanel(_ padding: CGFloat = 16) -> some View {
    self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
      .background(TravelTheme.sky.opacity(0.115), in: RoundedRectangle(cornerRadius: 21))
      .overlay {
        RoundedRectangle(cornerRadius: 21).strokeBorder(TravelTheme.sky.opacity(0.25))
          .allowsHitTesting(
            false)
      }
  }
}
private struct TripButton: ButtonStyle {
  var bright = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.callout.weight(.semibold)).padding(.horizontal, 13).padding(
      .vertical, 9
    )
    .foregroundStyle(bright ? TravelTheme.navy : Color.white)
    .background(bright ? TravelTheme.sky : TravelTheme.sky.opacity(0.17), in: Capsule())
    .opacity(configuration.isPressed ? 0.65 : 1)
  }
}
private struct JourneyDraft: Identifiable {
  let id = UUID()
  var entry: Entry?
  var plan = TripPlan()
  var first = Calendar.book.day(.now)
  var last = Calendar.book.day(.now, 2)
}

private struct StopDraft: Identifiable {
  let entry: Entry
  let item: TripStop
  var id: UUID { item.id }
}
struct TravelBoard: View {
  @EnvironmentObject var book: BookModel
  @Binding var picked: UUID?
  @State private var destination = Destination.catalog[0]
  @State private var draft: JourneyDraft?
  @State private var stop: StopDraft?
  @State private var deleteTrip: Entry?
  @State private var removeStop: TripStop?
  @State private var day = 0
  @State private var search = ""
  @State private var packing = ""
  @State private var favoritesOnly = false
  @State private var saving = false
  let c = Calendar.book
  var trips: [Entry] {
    book.items.filter { $0.kind == .vacation && $0.trip != nil }.sorted {
      ($0.start ?? .distantPast) < ($1.start ?? .distantPast)
    }
  }
  var current: Entry? {
    trips.first { $0.id == picked } ?? trips.first { ($0.end ?? .distantPast) > Date() }
      ?? trips.last
  }
  var favorites: Entry {
    book.journal["trip.favorites"] ?? Board.record("trip.favorites", "Favori rotalar")
  }
  func duration(_ e: Entry) -> Int {
    max(1, min(366, c.dateComponents([.day], from: e.start ?? .now, to: e.end ?? .now).day ?? 1))
  }
  func newTrip(_ place: Destination? = nil) {
    var d = JourneyDraft()
    if let place {
      d.plan.city = place.city
      d.plan.country = place.country
      d.plan.picture = place.picture
      d.plan.stops = place.sights.filter { chosen.contains($0) }.enumerated().map { index, name in
        TripStop(minute: 540 + index * 120, name: name, location: name)
      }
    }
    draft = d
  }
  func update(_ e: Entry, _ change: (inout TripPlan) -> Void) {
    guard !saving, var plan = book.snapshot.rows[e.id]?.trip, let first = e.start, let end = e.end
    else { return }
    change(&plan)
    do {
      let record = try plan.record(e, first: first, last: c.day(end, -1))
      saving = true
      book.save([record], onFailure: { saving = false }) {
        saving = false
        stop = nil
      }
    } catch { book.message = error.localizedDescription }
  }
  func edit(_ e: Entry, _ item: TripStop) {
    stop = StopDraft(entry: e, item: item)
  }
  var body: some View {
    GeometryReader { geo in
      let wide = geo.size.width >= 860
      let e = current
      let image = exploring ? destination.picture : (e?.trip?.picture ?? 8)
      ZStack {
        Scenery(index: image).scaleEffect(1.16).blur(radius: 38).opacity(0.65).background(
          TravelTheme.navy)
        LinearGradient(
          colors: [
            TravelTheme.ocean.opacity(0.78), TravelTheme.navy.opacity(0.85),
            TravelTheme.navy.opacity(0.98),
          ],
          startPoint: .topLeading, endPoint: .bottomTrailing)
        ScrollView {
          VStack(spacing: 16) {
            content(wide, image)
          }.frame(maxWidth: 1300).padding(20).frame(maxWidth: .infinity)
        }.id(exploring)
      }.clipped()
    }.foregroundStyle(.white).tint(TravelTheme.sky).environment(\.colorScheme, .dark)
      .sheet(item: $draft) { d in
        TripEditor(draft: d) { x in
          exploring = false
          ticketFilter = 0
          chosen = []
          picked = x.id
          day = 0
          packing = ""
        }.environmentObject(book)
      }
      .sheet(item: $stop) { draft in
        let e = draft.entry
        if let plan = e.trip {
          StopEditor(
            stop: draft.item, first: e.start ?? .now, days: duration(e), currency: plan.currency,
            saving: $saving
          ) { new in
            update(e) { p in
              if let i = p.stops.firstIndex(where: { $0.id == new.id }) {
                p.stops[i] = new
              } else {
                p.stops.append(new)
              }
            }
            day = new.day
          }.modifier(Issue())
        }
      }
      .alert(
        "Seyahati çöpe taşı?",
        isPresented: Binding(get: { deleteTrip != nil }, set: { if !$0 { deleteTrip = nil } }),
        presenting: deleteTrip
      ) { x in
        Button("Çöpe taşı", role: .destructive) {
          book.remove(x)
          picked = nil
          day = 0
        }
        Button("Vazgeç", role: .cancel) {}
      } message: {
        Text($0.title + " ve bu seyahatin durakları Çöp Kutusu’na taşınacak.")
      }
      .alert(
        "Durağı sil?",
        isPresented: Binding(get: { removeStop != nil }, set: { if !$0 { removeStop = nil } }),
        presenting: removeStop
      ) { s in
        Button("Sil", role: .destructive) {
          if let e = current { update(e) { $0.stops.removeAll { $0.id == s.id } } }
        }
        Button("Vazgeç", role: .cancel) {}
      } message: {
        Text($0.name)
      }
  }
  func documents(_ e: Entry) -> some View {
    let documents = book.items.filter { $0.parent == e.id && $0.kind == .document }
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label("Seyahat belgeleri", systemImage: "doc.text").font(.headline)
        Spacer()
        Button("+ Belge") { book.new(.document, parent: e) }.buttonStyle(TripButton())
      }
      if documents.isEmpty {
        Text("Bilet ve rezervasyon dosyalarını belgeye iliştirebilirsin.").font(.caption)
          .foregroundStyle(.white.opacity(0.78))
      }
      ForEach(documents) { file in
        Button {
          book.edit = file
        } label: {
          Label(file.title, systemImage: "paperclip")
        }.buttonStyle(.plain)
      }
    }.glassPanel()
  }
  var header: some View {
    VStack(spacing: 12) {
      HStack {
        Image(systemName: "airplane.departure").font(.title2).foregroundStyle(TravelTheme.sky)
        Text("Seyahat").font(.system(size: 24, weight: .bold))
        Spacer()
        Button("+ Seyahat planla") { newTrip() }.buttonStyle(TripButton(bright: true))
      }
      if !trips.isEmpty {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack {
            ForEach(trips) { e in
              Button(e.title + " · " + (e.start?.label("d MMM yy") ?? "")) {
                ticketFilter = 0
                picked = e.id
                day = 0
                packing = ""
              }
              .buttonStyle(TripButton(bright: current?.id == e.id))
            }
          }
        }
      }
    }
  }
  func hero(_ e: Entry?, _ image: Int) -> some View {
    ZStack(alignment: .leading) {
      Scenery(index: image)
      LinearGradient(
        colors: [TravelTheme.navy.opacity(0.74), .clear, TravelTheme.navy.opacity(0.86)],
        startPoint: .top,
        endPoint: .bottom)
      VStack(alignment: .leading, spacing: 7) {
        Text(e == nil ? "ROTA ÖNERİSİ" : "SEYAHATİM").tracking(2.2).font(.caption.bold())
        Text(e?.trip?.city ?? destination.city).font(
          .system(size: 52, weight: .bold, design: .rounded)
        ).minimumScaleFactor(0.45).lineLimit(2)
        Text(e?.trip?.country ?? (destination.country + " · " + destination.currency)).font(.title3)
        Spacer()
        if let e, let plan = e.trip, let first = e.start, let end = e.end {
          HStack {
            Text(first.label("d MMM") + " – " + c.day(end, -1).label("d MMM yyyy")).font(
              .title3.bold())
            Spacer()
            ShareLink(item: plan.summary(first: first)) {
              Image(systemName: "square.and.arrow.up").frame(width: 34, height: 34).background(
                .white.opacity(0.15), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Günlük rotayı paylaş")
          }
          HStack {
            Text(String(duration(e)) + " gün  ·  " + String(plan.people) + " kişi").font(.callout)
            Spacer()
            Button("Düzenle") {
              draft = JourneyDraft(entry: e, plan: plan, first: first, last: c.day(end, -1))
            }.buttonStyle(TripButton())
          }
        } else {
          Button("Bu rotayı planla  ↗") { newTrip(destination) }.buttonStyle(
            TripButton(bright: true))
        }
      }.padding(23)
    }.frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 26))
      .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.22)) }
  }
  var discover: some View {
    let list = Destination.catalog.filter { city in
      (!favoritesOnly || favorites[String(city.id)] == "1")
        && (search.isEmpty
          || ([city.city, city.country] + city.aliases).contains {
            $0.range(of: search, options: [.caseInsensitive, .diacriticInsensitive]) != nil
          })
    }
    return VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Rotaları keşfet").font(.title3.bold())
        Spacer()
        Button {
          favoritesOnly.toggle()
        } label: {
          Image(systemName: favoritesOnly ? "heart.fill" : "heart").foregroundStyle(TravelTheme.sky)
        }.buttonStyle(.plain).accessibilityLabel("Favorileri filtrele")
      }
      HStack {
        Image(systemName: "magnifyingglass")
        TextField("Şehir veya ülke ara", text: $search).textFieldStyle(.plain)
      }.padding(10).background(.white.opacity(0.10), in: Capsule())
      if list.isEmpty { Text("Eşleşen rota yok. Kendi seyahatini ekleyebilirsin.").font(.callout) }
      ScrollView {
        LazyVStack(spacing: 12) {
          ForEach(list) { place in
            HStack(spacing: 12) {
              Button {
                if destination.id != place.id {
                  chosen = []
                  destination = place
                }
              } label: {
                HStack(spacing: 12) {
                  Scenery(index: place.picture).frame(width: 68, height: 45).clipShape(
                    RoundedRectangle(cornerRadius: 11))
                  VStack(alignment: .leading, spacing: 4) {
                    Text(place.city).font(.headline).foregroundStyle(
                      destination.id == place.id ? TravelTheme.sky : .white)
                    Label(place.country + " · " + place.currency, systemImage: "mappin").font(
                      .caption
                    ).foregroundStyle(
                      .white.opacity(0.73))
                  }
                  Spacer()
                }.contentShape(Rectangle())
              }.buttonStyle(.plain)
              let key = String(place.id)
              Button {
                book.updateJournal(favorites) { $0[key] = $0[key] == "1" ? "" : "1" }
              } label: {
                Image(systemName: favorites[key] == "1" ? "heart.fill" : "heart").foregroundStyle(
                  TravelTheme.sky
                ).frame(width: 26, height: 32)
              }.buttonStyle(.plain).accessibilityLabel(place.city + " favori")
            }
          }
        }
      }.frame(height: 460)
    }.glassPanel()
  }
  func itinerary(_ e: Entry, _ plan: TripPlan) -> some View {
    let items = plan.ordered.filter { $0.day == day }
    return VStack(alignment: .leading, spacing: 15) {
      HStack {
        Text("Günlük rota").font(.title3.bold())
        Spacer()
        Button("+ Durak") { edit(e, TripStop(day: day)) }.buttonStyle(TripButton(bright: true))
      }
      ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
          HStack {
            ForEach(0..<duration(e), id: \.self) { i in
              Button(c.day(e.start ?? .now, i).label("d MMM")) { day = i }.buttonStyle(
                TripButton(bright: day == i)
              ).id(i)
            }
          }
        }.onChange(of: day) { _, d in reader.scrollTo(d) }
      }
      if items.isEmpty {
        Text("Bu gün için durak ekle veya aşağıdaki önerilerden birini seç.").foregroundStyle(
          .white.opacity(0.76)
        ).padding(.vertical, 15)
      }
      ForEach(items) { x in
        HStack {
          Button {
            update(e) { p in
              if let i = p.stops.firstIndex(where: { $0.id == x.id }) { p.stops[i].done.toggle() }
            }
          } label: {
            Image(systemName: x.done ? "checkmark.circle.fill" : x.icon).frame(
              width: 36, height: 36
            ).background(TravelTheme.sky.opacity(0.17), in: Circle()).foregroundStyle(
              TravelTheme.sky)
          }.buttonStyle(.plain).disabled(saving).accessibilityLabel("Durak durumunu değiştir")
          Button {
            edit(e, x)
          } label: {
            VStack(alignment: .leading, spacing: 4) {
              Text(x.clock + "   " + x.name).font(.headline).strikethrough(x.done)
              Text(
                [x.type, x.location, x.cost > 0 ? plan.price(x.cost) : ""].filter { !$0.isEmpty }
                  .joined(separator: " · ")
              ).font(.caption).foregroundStyle(.white.opacity(0.76))
            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
          }.buttonStyle(.plain)
          map(x.location.isEmpty ? x.name : x.location, plan.city)
          Button {
            removeStop = x
          } label: {
            Image(systemName: "trash")
          }.buttonStyle(.plain).accessibilityLabel("Durağı sil")
        }
      }
      Divider()
      HStack {
        ForEach(["Uçuş", "Konaklama", "Bilet"], id: \.self) { label in
          Button(label) { edit(e, TripStop(day: day, type: label)) }.buttonStyle(TripButton())
        }
      }
    }.glassPanel()
  }
  @ViewBuilder func map(_ name: String, _ city: String) -> some View {
    var components: URLComponents {
      var u = URLComponents(string: "https://maps.apple.com/")!
      u.queryItems = [URLQueryItem(name: "q", value: name + ", " + city)]
      return u
    }
    if let url = components.url {
      Link(destination: url) { Image(systemName: "location.fill") }.accessibilityLabel(
        "Haritada aç")
    }
  }
  @ViewBuilder func suggestions(_ e: Entry?, _ p: TripPlan) -> some View {
    if let place = Destination.match(p.city) {
      VStack(alignment: .leading, spacing: 14) {
        Text("Görülmesi gerekenler · " + place.currency).font(.headline)
        ForEach(place.sights, id: \.self) { sight in
          HStack {
            Image(systemName: "mappin.circle.fill").foregroundStyle(TravelTheme.sky)
            Text(sight)
            Spacer()
            map(sight, p.city)
            if let e {
              let found = p.stops.contains { $0.name == sight && $0.day == day }
              Button(found ? "Eklendi" : "+ Ekle") {
                edit(e, TripStop(day: day, name: sight, location: sight))
              }.buttonStyle(TripButton()).disabled(found)
            } else {
              Button(chosen.contains(sight) ? "✓ Seçildi" : "+ Seç") {
                if !chosen.insert(sight).inserted { chosen.remove(sight) }
              }.buttonStyle(TripButton(bright: chosen.contains(sight)))
            }
          }
        }
      }.glassPanel()
    }
  }
  func budget(_ p: TripPlan) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Label("Seyahat bütçesi", systemImage: "wallet.pass").font(.headline)
      Text(p.price(p.total)).font(.system(size: 30, weight: .bold, design: .rounded))
      if p.budget > 0 {
        ProgressView(value: min(1, NSDecimalNumber(decimal: p.total / p.budget).doubleValue))
        Text((p.total > p.budget ? "Bütçe aşımı  " : "Kalan  ") + p.price(abs(p.budget - p.total)))
          .foregroundStyle(p.total > p.budget ? .orange : TravelTheme.sky)
      }
      LabeledContent("Ödenen", value: p.price(p.paid))
      LabeledContent("Bekleyen", value: p.price(p.total - p.paid))
      LabeledContent("Kişi başı", value: p.price(p.total / Decimal(max(1, p.people))))
      Text("Seyahat giderleri finans bakiyeni değiştirmez.").font(.caption).foregroundStyle(
        .white.opacity(0.7))
    }.glassPanel()
  }
  func packingList(_ e: Entry, _ p: TripPlan) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("Hazırlık listesi").font(.headline)
        Spacer()
        Text(String(p.checklist.filter(\.done).count) + " / " + String(p.checklist.count))
      }
      ForEach(p.checklist) { item in
        HStack {
          Button {
            update(e) { x in
              if let i = x.checklist.firstIndex(where: { $0.id == item.id }) {
                x.checklist[i].done.toggle()
              }
            }
          } label: {
            Label(item.title, systemImage: item.done ? "checkmark.circle.fill" : "circle")
              .strikethrough(item.done)
          }.buttonStyle(.plain)
          Spacer()
          Button {
            update(e) { $0.checklist.removeAll { $0.id == item.id } }
          } label: {
            Image(systemName: "minus.circle")
          }.buttonStyle(.plain).accessibilityLabel("Listeden kaldır")
        }
      }
      HStack {
        TextField("Listeye ekle", text: $packing).textFieldStyle(.roundedBorder)
        Button("Ekle") {
          let text = packing
          update(e) { $0.checklist.append(Check(title: text)) }
          packing = ""
        }.buttonStyle(TripButton()).disabled(
          packing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.disabled(saving).glassPanel()
  }
  @State private var exploring = false
  @State private var ticketFilter = 0
  @State private var chosen = Set<String>()
  private var exploreCard: some View {
    Button {
      exploring = true
    } label: {
      HStack(spacing: 16) {
        Image(systemName: "safari.fill").font(.largeTitle)
        VStack(alignment: .leading, spacing: 5) {
          Text("Yeni rota keşfet").font(.title2.bold())
          Text("\(Destination.catalog.count) rota · Şehir rehberleri ve favorilerin").font(.callout)
        }
        Spacer()
        Image(systemName: "arrow.up.right.circle.fill").font(.title)
      }.padding(22).background {
        ZStack {
          Scenery(index: 4)
          LinearGradient(
            colors: [TravelTheme.navy.opacity(0.95), TravelTheme.navy.opacity(0.35)],
            startPoint: .leading,
            endPoint: .trailing)
        }
      }.clipShape(RoundedRectangle(cornerRadius: 21))
    }.buttonStyle(.plain)
  }
  @ViewBuilder private func content(_ wide: Bool, _ image: Int) -> some View {
    let layout =
      wide
      ? AnyLayout(HStackLayout(alignment: .top, spacing: 16)) : AnyLayout(VStackLayout(spacing: 14))
    if exploring {
      HStack {
        Button("‹  Seyahate dön") { exploring = false }.buttonStyle(TripButton())
        Spacer()
        Text("Yeni rota keşfet").font(.title2.bold())
      }
      layout {
        VStack(spacing: 14) {
          hero(nil, image).frame(height: wide ? 340 : 275)
          suggestions(nil, TripPlan(city: destination.city))
        }
        discover
      }
    } else {
      header
      if let e = current, let p = e.trip {
        layout {
          hero(e, image).frame(height: 248)
          tracker(e, p, "Biletler", "Bilet", "ticket.fill")
        }
        layout {
          tracker(e, p, "Konaklama", "Konaklama", "bed.double.fill")
          tracker(e, p, "Gezilecek yerler", "Gezi", "map.fill")
        }
        layout {
          VStack(spacing: 14) {
            itinerary(e, p)
            suggestions(e, p)
          }
          VStack(spacing: 14) {
            budget(p)
            packingList(e, p)
          }
        }
        documents(e)
        if !p.notes.isEmpty { Text(p.notes).textSelection(.enabled).glassPanel() }
        HStack {
          NavigationLink("Takvim etkisini incele") { Adjustments(item: e) }.buttonStyle(
            TripButton())
          Spacer()
          Button("Seyahati sil") { deleteTrip = e }.buttonStyle(TripButton())
        }
      } else {
        VStack(alignment: .leading, spacing: 12) {
          Text("İlk seyahatini planla").font(.title.bold())
          Text(
            "Gidiş ve dönüş tarihlerini seç. Biletlerini, otelini ve günlük rotanı burada takip et."
          ).frame(maxWidth: 360, alignment: .leading)
          Button("Plan oluştur") { newTrip() }.buttonStyle(TripButton(bright: true))
        }.padding(28).frame(maxWidth: .infinity, minHeight: 260, alignment: .leading).background {
          ZStack {
            Scenery(index: 8)
            LinearGradient(
              colors: [TravelTheme.navy, .clear], startPoint: .leading, endPoint: .trailing)
          }
        }.clipShape(RoundedRectangle(cornerRadius: 24))
      }
      exploreCard
    }
  }
  private func tracker(_ e: Entry, _ p: TripPlan, _ title: String, _ type: String, _ icon: String)
    -> some View
  {
    let ticket = type == "Bilet"
    let hotel = type == "Konaklama"
    let rows = ticket ? p.tickets : p.ordered.filter { $0.type == type }
    let bought = rows.filter { $0.booked == true }.count
    let pending = rows.filter { $0.booked == false }.count
    let shown = rows.filter {
      !ticket || ticketFilter == 0 || (ticketFilter == 1 ? $0.booked == false : $0.booked == true)
    }
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label(title, systemImage: icon).font(.title3.bold())
        Spacer()
        Button(hotel ? "+ Otel" : ticket ? "+ Bilet" : "+ Yer") {
          edit(
            e,
            TripStop(
              day: day, minute: hotel ? 840 : 600, type: type, booked: type == "Gezi" ? nil : false,
              checkOutDay: hotel ? duration(e) - 1 : nil))
        }.buttonStyle(TripButton(bright: true))
      }
      if ticket {
        Picker("Bilet durumu", selection: $ticketFilter) {
          Text("Tümü (\(rows.count))").tag(0)
          Text("Alınacak (\(pending))").tag(1)
          Text("Alınan (\(bought))").tag(2)
        }.pickerStyle(.segmented).labelsHidden()
      }
      if shown.isEmpty {
        Text(
          ticket
            ? (rows.isEmpty
              ? "Gidiş, dönüş veya etkinlik biletlerini ekle." : "Bu durumda bilet yok.")
            : hotel
              ? "Otel adını ve konaklama tarihlerini ekle." : "Görmek istediğin yerleri listele."
        ).font(.callout).foregroundStyle(.white.opacity(0.72)).padding(.vertical, 12)
      }
      ForEach(shown) { x in
        trackingRow(e, p, x, visit: type == "Gezi")
      }
    }.glassPanel()
  }
  private func trackingRow(_ e: Entry, _ p: TripPlan, _ x: TripStop, visit: Bool) -> some View {
    let first = e.start ?? .now
    let marked = visit ? x.done : x.booked == true
    let hotel = x.type == "Konaklama"
    let state =
      visit
      ? (marked ? "Gezildi" : "Planlandı")
      : marked
        ? (hotel ? "Onaylandı" : "Alındı")
        : x.booked == nil ? "Kontrol et" : hotel ? "Onay bekliyor" : "Alınacak"
    let end = hotel ? x.checkOutDay.map { " → " + c.day(first, $0).label("d MMM") } ?? "" : ""
    return HStack(spacing: 11) {
      Button {
        update(e) { plan in
          if let i = plan.stops.firstIndex(where: { $0.id == x.id }) {
            if visit { plan.stops[i].done.toggle() } else { plan.stops[i].booked = !marked }
          }
        }
      } label: {
        Image(systemName: marked ? "checkmark.circle.fill" : "circle").font(.title2)
          .foregroundStyle(marked ? Color.mint : TravelTheme.sky)
      }
      .buttonStyle(.plain).accessibilityLabel(x.name + " · " + state + " durumunu değiştir")
      Button {
        edit(e, x)
      } label: {
        VStack(alignment: .leading, spacing: 4) {
          Text(x.name).font(.headline)
          Text(c.day(first, x.day).label("d MMM") + " · " + x.clock + end).font(.caption)
            .foregroundStyle(.white.opacity(0.75))
          if hotel && !x.location.isEmpty { Text(x.location).font(.caption) }
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain)
      if visit || hotel { map(x.location.isEmpty ? x.name : x.location, p.city) }
      Text(state).font(.caption.bold()).foregroundStyle(
        marked ? Color.mint : visit ? TravelTheme.sky : .orange)
      Button {
        removeStop = x
      } label: {
        Image(systemName: "trash")
      }.buttonStyle(.plain).accessibilityLabel("Durağı sil")
    }.padding(10).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
  }
}

private struct TripEditor: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.dismiss) var dismiss
  @State var draft: JourneyDraft
  let saved: (Entry) -> Void
  @State private var saving = false
  let c = Calendar.book
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(draft.entry == nil ? "Seyahat planla" : "Seyahati düzenle").font(.title2.bold())
        Spacer()
        Button("Vazgeç") { dismiss() }.buttonStyle(TripButton())
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          HStack {
            TextField("Şehir / varış yeri", text: $draft.plan.city).onChange(of: draft.plan.city) {
              old, new in
              if let place = Destination.match(new) {
                draft.plan.country = place.country
                draft.plan.picture = place.picture
              } else if Destination.match(old) != nil {
                draft.plan.country = ""
                draft.plan.picture = 8
              }
            }
            TextField("Ülke", text: $draft.plan.country)
          }
          Text("Kapak").font(.headline)
          LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
            ForEach(0..<9, id: \.self) { i in
              Button {
                draft.plan.picture = i
              } label: {
                Scenery(index: i).frame(height: 68).clipShape(RoundedRectangle(cornerRadius: 10))
                  .overlay {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(
                      i == draft.plan.picture ? TravelTheme.sky : .clear, lineWidth: 3)
                  }
                  .contentShape(Rectangle())
              }.buttonStyle(.plain).accessibilityLabel(
                i < 6 ? Destination.catalog[i].city : ["Deniz", "Dağ", "Uçuş"][i - 6])
            }
          }
          DatePicker("Gidiş", selection: $draft.first, displayedComponents: .date)
            .onChange(of: draft.first) { old, new in
              let length = max(0, c.dateComponents([.day], from: old, to: draft.last).day ?? 0)
              draft.last = c.day(new, length)
            }
          DatePicker(
            "Dönüş", selection: $draft.last, in: draft.first..., displayedComponents: .date)
          Stepper(
            "Kişi sayısı   " + String(draft.plan.people), value: $draft.plan.people, in: 1...99)
          HStack {
            Text("Bütçe")
            TextField("Tutar", value: $draft.plan.budget, format: .number)
            Picker("Para birimi", selection: $draft.plan.currency) {
              ForEach(
                [
                  "TRY", "EUR", "USD", "GBP", "QAR", "JPY", "CHF", "AED", "CAD", "AUD", "THB",
                  "KRW",
                ], id: \.self
              ) { Text($0).tag($0) }
            }.labelsHidden().disabled(draft.plan.stops.contains { $0.cost > 0 })
          }
          TextField("Yol arkadaşları, adresler ve notlar", text: $draft.plan.notes, axis: .vertical)
            .lineLimit(2...6)
        }.textFieldStyle(.roundedBorder).glassPanel()
      }
      Button("Seyahati kaydet") {
        do {
          let x = try draft.plan.record(draft.entry, first: draft.first, last: draft.last)
          saving = true
          book.save([x], onFailure: { saving = false }) {
            saved(x)
            dismiss()
          }
        } catch { book.message = error.localizedDescription }
      }.buttonStyle(TripButton(bright: true)).disabled(
        draft.plan.city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }.padding(20).background(TravelTheme.navy).foregroundStyle(.white).tint(TravelTheme.sky)
      .environment(
        \.colorScheme, .dark
      )
      .disabled(saving).interactiveDismissDisabled(saving).modifier(Issue())
      #if os(macOS)
        .frame(width: 540, height: 660)
      #endif
  }
}

private struct StopEditor: View {
  @State var stop: TripStop
  let first: Date
  let days: Int
  let currency: String
  @Binding var saving: Bool
  let save: (TripStop) -> Void
  @Environment(\.dismiss) var dismiss
  let c = Calendar.book
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(
        stop.type == "Konaklama"
          ? "Konaklama" : stop.isTicket ? "Bilet ayrıntıları" : "Rota ayrıntıları"
      ).font(.title2.bold())
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          Picker("Tür", selection: $stop.type) {
            ForEach(TripStop.categories, id: \.self) { Text($0).tag($0) }
          }
          TextField("Yer, uçuş veya otel adı", text: $stop.name)
          TextField("Adres / güzergâh", text: $stop.location)
          DatePicker(
            stop.type == "Konaklama" ? "Giriş" : "Gün",
            selection: Binding(
              get: { c.day(first, stop.day) },
              set: {
                stop.day = c.dateComponents([.day], from: c.day(first), to: c.day($0)).day ?? 0
              }), in: first...c.day(first, days - 1), displayedComponents: .date)
          DatePicker(
            "Yerel saat",
            selection: Binding(
              get: { c.at(c.day(first, stop.day), stop.minute) },
              set: {
                stop.minute = c.component(.hour, from: $0) * 60 + c.component(.minute, from: $0)
              }), displayedComponents: .hourAndMinute)
          HStack {
            Text("Toplam tutar · " + currency)
            TextField("Tutar", value: $stop.cost, format: .number)
          }
          if stop.type == "Konaklama" {
            DatePicker(
              "Çıkış",
              selection: Binding(
                get: { c.day(first, max(stop.day, stop.checkOutDay ?? days - 1)) },
                set: {
                  stop.checkOutDay = c.dateComponents([.day], from: c.day(first), to: c.day($0)).day
                }), in: c.day(first, stop.day)...c.day(first, days - 1), displayedComponents: .date)
          }
          if stop.type == "Gezi" {
            Toggle(
              "Giriş bileti gerekiyor",
              isOn: Binding(
                get: { stop.needsTicket == true },
                set: {
                  stop.needsTicket = $0
                  if $0 && stop.booked == nil { stop.booked = false }
                }))
          }
          if stop.isTicket || stop.type == "Konaklama" {
            Toggle(
              stop.isTicket ? "Bileti aldım" : "Rezervasyon onaylandı",
              isOn: Binding(get: { stop.booked == true }, set: { stop.booked = $0 }))
            TextField(
              "PNR / rezervasyon kodu",
              text: Binding(get: { stop.bookingCode ?? "" }, set: { stop.bookingCode = $0 }))
          }
          Toggle("Ödendi", isOn: $stop.paid)
          TextField("Rezervasyon, terminal, saat ve notlar", text: $stop.memo, axis: .vertical)
            .lineLimit(3...7)
        }.textFieldStyle(.roundedBorder).glassPanel()
      }
      HStack {
        Button("Vazgeç") { dismiss() }.buttonStyle(TripButton())
        Spacer()
        Button("Kaydet") {
          var item = stop
          if item.type == "Konaklama" {
            item.checkOutDay = max(item.day, item.checkOutDay ?? days - 1)
          }
          if item.isTicket || item.type == "Konaklama" { item.booked = item.booked ?? false }
          save(item)
        }.buttonStyle(TripButton(bright: true)).disabled(
          stop.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || stop.cost < 0)
      }
    }.padding(20).background(TravelTheme.navy).foregroundStyle(.white).tint(TravelTheme.sky)
      .environment(
        \.colorScheme, .dark
      )
      .disabled(saving).interactiveDismissDisabled(saving)
      #if os(macOS)
        .frame(width: 480, height: 615)
      #endif
  }
}
