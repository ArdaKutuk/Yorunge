import Foundation

struct Destination: Identifiable {
  let id: Int
  let city: String
  let country: String
  let aliases: [String]
  let sights: [String]
  let currency: String
  var picture: Int {
    id < 6
      ? id
      : ["Phuket", "Pattaya", "Miami", "Denpasar", "Cancún", "Ha Long", "Antalya", "Los Angeles"]
        .contains(city) ? 6 : 8
  }
  // Euromonitor international arrivals 2018, top 50 plus Doha and Cappadocia.
  // IDs are persisted in favorites and independent of the nine cover images.
  static let catalog: [Destination] = [
    .init(
      id: 0, city: "Doha", country: "Katar", aliases: ["doha"],
      sights: ["Corniche", "İslam Sanatları Müzesi", "Souq Waqif", "West Bay", "The Pearl"],
      currency: "QAR"),
    .init(
      id: 1, city: "İstanbul", country: "Türkiye", aliases: ["istanbul"],
      sights: ["Ortaköy", "Galata Kulesi", "Balat", "Topkapı Sarayı", "Kadıköy"], currency: "TRY"),
    .init(
      id: 2, city: "Paris", country: "Fransa", aliases: ["paris"],
      sights: ["Eyfel Kulesi", "Louvre", "Montmartre", "Seine kıyısı"], currency: "EUR"),
    .init(
      id: 3, city: "Roma", country: "İtalya", aliases: ["rome", "roma"],
      sights: ["Kolezyum", "Trevi Çeşmesi", "Pantheon", "Trastevere"], currency: "EUR"),
    .init(
      id: 4, city: "Kapadokya", country: "Türkiye",
      aliases: ["kapadokya", "cappadocia", "goreme", "urgup"],
      sights: ["Göreme Açık Hava Müzesi", "Uçhisar Kalesi", "Paşabağları", "Güvercinlik Vadisi"],
      currency: "TRY"),
    .init(
      id: 5, city: "Tokyo", country: "Japonya", aliases: ["tokyo"],
      sights: ["Tokyo Kulesi", "Shibuya", "Sensō-ji", "Ueno Parkı"], currency: "JPY"),
    .init(
      id: 6, city: "Hong Kong", country: "Çin", aliases: ["hongkong"],
      sights: ["Victoria Peak", "Star Ferry", "Man Mo Tapınağı"], currency: "HKD"),
    .init(
      id: 7, city: "Bangkok", country: "Tayland", aliases: [],
      sights: ["Wat Arun", "Büyük Saray", "Wat Pho"], currency: "THB"),
    .init(
      id: 8, city: "Londra", country: "Birleşik Krallık", aliases: ["london"],
      sights: ["Tower Bridge", "British Museum", "Hyde Park"], currency: "GBP"),
    .init(
      id: 9, city: "Makao", country: "Çin", aliases: ["macau", "macao"],
      sights: ["Senado Meydanı", "Aziz Paul Harabeleri", "A-Ma Tapınağı"], currency: "MOP"),
    .init(
      id: 10, city: "Singapur", country: "Singapur", aliases: ["singapore"],
      sights: ["Gardens by the Bay", "Merlion Park", "Chinatown"], currency: "SGD"),
    .init(
      id: 11, city: "Dubai", country: "Birleşik Arap Emirlikleri", aliases: [],
      sights: ["Burç Halife", "Al Fahidi", "Dubai Marina"], currency: "AED"),
    .init(
      id: 12, city: "New York", country: "ABD", aliases: ["nyc", "new york city"],
      sights: ["Central Park", "Brooklyn Köprüsü", "Metropolitan Sanat Müzesi"], currency: "USD"),
    .init(
      id: 13, city: "Kuala Lumpur", country: "Malezya", aliases: [],
      sights: ["Petronas Kuleleri", "Merdeka Meydanı", "KLCC Parkı"], currency: "MYR"),
    .init(
      id: 14, city: "Delhi", country: "Hindistan", aliases: ["new delhi", "yeni delhi"],
      sights: ["Kızıl Kale", "Kutub Minar", "Hümayun Türbesi"], currency: "INR"),
    .init(
      id: 15, city: "Antalya", country: "Türkiye", aliases: [],
      sights: ["Kaleiçi", "Hadrian Kapısı", "Düden Şelalesi"], currency: "TRY"),
    .init(
      id: 16, city: "Shenzhen", country: "Çin", aliases: [],
      sights: ["Lianhuashan Parkı", "Dafen", "Ping An Finans Merkezi"], currency: "CNY"),
    .init(
      id: 17, city: "Mumbai", country: "Hindistan", aliases: ["bombay"],
      sights: ["Hindistan Geçidi", "Marine Drive", "Elephanta Mağaraları"], currency: "INR"),
    .init(
      id: 18, city: "Phuket", country: "Tayland", aliases: [],
      sights: ["Eski Şehir", "Wat Chalong", "Kata Plajı"], currency: "THB"),
    .init(
      id: 19, city: "Pattaya", country: "Tayland", aliases: [],
      sights: ["Hakikat Tapınağı", "Jomtien Plajı", "Koh Larn"], currency: "THB"),
    .init(
      id: 20, city: "Taipei", country: "Tayvan", aliases: ["taypey"],
      sights: ["Taipei 101", "Longshan Tapınağı", "Shilin Gece Pazarı"], currency: "TWD"),
    .init(
      id: 21, city: "Mekke", country: "Suudi Arabistan", aliases: ["mecca", "makkah"],
      sights: ["Mescid-i Haram", "Hira Mağarası", "Arafat Dağı"], currency: "SAR"),
    .init(
      id: 22, city: "Guangzhou", country: "Çin", aliases: ["kanton"],
      sights: ["Kanton Kulesi", "Shamian Adası", "Yuexiu Parkı"], currency: "CNY"),
    .init(
      id: 23, city: "Prag", country: "Çekya", aliases: ["prague", "praha"],
      sights: ["Karl Köprüsü", "Prag Kalesi", "Astronomik Saat"], currency: "CZK"),
    .init(
      id: 24, city: "Medine", country: "Suudi Arabistan", aliases: ["medina", "madinah"],
      sights: ["Mescid-i Nebevî", "Kuba Mescidi", "Uhud Dağı"], currency: "SAR"),
    .init(
      id: 25, city: "Seul", country: "Güney Kore", aliases: ["seoul"],
      sights: ["Gyeongbokgung Sarayı", "Bukchon Hanok Köyü", "N Seul Kulesi"], currency: "KRW"),
    .init(
      id: 26, city: "Amsterdam", country: "Hollanda", aliases: [],
      sights: ["Rijksmuseum", "Jordaan", "Vondelpark"], currency: "EUR"),
    .init(
      id: 27, city: "Agra", country: "Hindistan", aliases: [],
      sights: ["Tac Mahal", "Agra Kalesi", "Mehtab Bagh"], currency: "INR"),
    .init(
      id: 28, city: "Miami", country: "ABD", aliases: [],
      sights: ["Wynwood Walls", "Little Havana", "Vizcaya Müzesi"], currency: "USD"),
    .init(
      id: 29, city: "Osaka", country: "Japonya", aliases: [],
      sights: ["Osaka Kalesi", "Dotonbori", "Kuromon Pazarı"], currency: "JPY"),
    .init(
      id: 30, city: "Los Angeles", country: "ABD", aliases: ["la"],
      sights: ["Griffith Gözlemevi", "Getty Center", "Venice Beach"], currency: "USD"),
    .init(
      id: 31, city: "Şanghay", country: "Çin", aliases: ["shanghai"],
      sights: ["The Bund", "Yu Bahçesi", "Şanghay Kulesi"], currency: "CNY"),
    .init(
      id: 32, city: "Ho Chi Minh", country: "Vietnam",
      aliases: ["saygon", "saigon", "ho chi minh city"],
      sights: ["Ben Thanh Pazarı", "Bağımsızlık Sarayı", "Merkez Postanesi"], currency: "VND"),
    .init(
      id: 33, city: "Denpasar", country: "Endonezya", aliases: ["bali"],
      sights: ["Bali Müzesi", "Sanur Plajı", "Bajra Sandhi Anıtı"], currency: "IDR"),
    .init(
      id: 34, city: "Barselona", country: "İspanya", aliases: ["barcelona"],
      sights: ["Sagrada Família", "Park Güell", "Gotik Mahalle"], currency: "EUR"),
    .init(
      id: 35, city: "Las Vegas", country: "ABD", aliases: [],
      sights: ["The Strip", "Fremont Street", "Bellagio Fıskiyeleri"], currency: "USD"),
    .init(
      id: 36, city: "Milano", country: "İtalya", aliases: ["milan"],
      sights: ["Duomo", "Galleria Vittorio Emanuele II", "Sforza Kalesi"], currency: "EUR"),
    .init(
      id: 37, city: "Chennai", country: "Hindistan", aliases: ["madras"],
      sights: ["Marina Plajı", "Kapaleeshwarar Tapınağı", "Fort St. George"], currency: "INR"),
    .init(
      id: 38, city: "Viyana", country: "Avusturya", aliases: ["vienna", "wien"],
      sights: ["Schönbrunn Sarayı", "Belvedere Sarayı", "Aziz Stefan Katedrali"], currency: "EUR"),
    .init(
      id: 39, city: "Johor Bahru", country: "Malezya", aliases: [],
      sights: ["Sultan Abu Bakar Camii", "Jalan Tan Hiok Nee", "Danga Bay"], currency: "MYR"),
    .init(
      id: 40, city: "Jaipur", country: "Hindistan", aliases: [],
      sights: ["Amber Kalesi", "Hawa Mahal", "Şehir Sarayı"], currency: "INR"),
    .init(
      id: 41, city: "Cancún", country: "Meksika", aliases: [],
      sights: ["Playa Delfines", "El Rey Harabeleri", "Maya Müzesi"], currency: "MXN"),
    .init(
      id: 42, city: "Berlin", country: "Almanya", aliases: [],
      sights: ["Brandenburg Kapısı", "Müzeler Adası", "East Side Gallery"], currency: "EUR"),
    .init(
      id: 43, city: "Kahire", country: "Mısır", aliases: ["cairo"],
      sights: ["Gize Piramitleri", "Han el-Halili", "Mısır Müzesi"], currency: "EGP"),
    .init(
      id: 44, city: "Atina", country: "Yunanistan", aliases: ["athens", "athina"],
      sights: ["Akropolis", "Plaka", "Antik Agora"], currency: "EUR"),
    .init(
      id: 45, city: "Orlando", country: "ABD", aliases: [],
      sights: ["Lake Eola Park", "Universal Orlando", "Walt Disney World"], currency: "USD"),
    .init(
      id: 46, city: "Moskova", country: "Rusya", aliases: ["moscow", "moskva"],
      sights: ["Kızıl Meydan", "Kremlin", "Gorki Parkı"], currency: "RUB"),
    .init(
      id: 47, city: "Venedik", country: "İtalya", aliases: ["venice", "venezia"],
      sights: ["San Marco Meydanı", "Rialto Köprüsü", "Dükler Sarayı"], currency: "EUR"),
    .init(
      id: 48, city: "Madrid", country: "İspanya", aliases: [],
      sights: ["Prado Müzesi", "Retiro Parkı", "Plaza Mayor"], currency: "EUR"),
    .init(
      id: 49, city: "Ha Long", country: "Vietnam", aliases: ["halong"],
      sights: ["Ha Long Körfezi", "Sung Sot Mağarası", "Ti Top Adası"], currency: "VND"),
    .init(
      id: 50, city: "Riyad", country: "Suudi Arabistan", aliases: ["riyadh"],
      sights: ["Masmak Kalesi", "Kingdom Centre", "Suudi Ulusal Müzesi"], currency: "SAR"),
    .init(
      id: 51, city: "Dublin", country: "İrlanda", aliases: [],
      sights: ["Trinity College", "Temple Bar", "Phoenix Park"], currency: "EUR"),
  ]
  static func match(_ city: String) -> Destination? {
    let key = city.trimmingCharacters(in: .whitespacesAndNewlines).folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    return catalog.first {
      !key.isEmpty
        && ($0.aliases.contains(key)
          || $0.city.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX")) == key)
    }
  }
}

struct TripStop: Identifiable, Codable, Equatable {
  var id = UUID()
  var day = 0
  var minute = 600
  var name = ""
  var type = "Gezi"
  var location = ""
  var memo = ""
  var cost: Decimal = 0
  var paid = false
  var done = false
  var booked: Bool?
  var bookingCode: String?
  var checkOutDay: Int?
  var needsTicket: Bool?
  var isTicket: Bool {
    ["Uçuş", "Tren", "Otobüs", "Feribot", "Bilet"].contains(type)
      || (type == "Gezi" && needsTicket == true)
  }
  var clock: String { String(format: "%02d:%02d", minute / 60, minute % 60) }
  static let categories = [
    "Gezi", "Uçuş", "Konaklama", "Tren", "Otobüs", "Feribot", "Araç", "Yemek", "Bilet", "Diğer",
  ]
  var icon: String {
    switch type {
    case "Uçuş": return "airplane"
    case "Konaklama": return "bed.double.fill"
    case "Otobüs": return "bus.fill"
    case "Feribot": return "ferry.fill"
    case "Tren": return "tram.fill"
    case "Araç": return "car.fill"
    case "Yemek": return "fork.knife"
    case "Bilet": return "ticket.fill"
    case "Gezi": return "camera.fill"
    default: return "mappin.and.ellipse"
    }
  }
}

struct TripPlan: Codable {
  var city = ""
  var country = ""
  var people = 1
  var budget: Decimal = 0
  var currency = "TRY"
  var picture = 8
  var stops = [TripStop]()
  var notes = ""
  var checklist = [
    "Kimlik / pasaport", "Bilet ve rezervasyonlar", "Seyahat sigortası", "Şarj cihazı", "İlaçlar",
  ].map { Check(title: $0) }
  var tickets: [TripStop] { ordered.filter(\.isTicket) }
  var total: Decimal { stops.reduce(0) { $0 + $1.cost } }
  var paid: Decimal { stops.filter(\.paid).reduce(0) { $0 + $1.cost } }
  var ordered: [TripStop] {
    stops.sorted { ($0.day, $0.minute, $0.name) < ($1.day, $1.minute, $1.name) }
  }
  func price(_ value: Decimal) -> String {
    value.formatted(.currency(code: currency).locale(Locale(identifier: "tr_TR")))
  }
  func summary(first: Date) -> String {
    var lines = [city + (country.isEmpty ? "" : " · " + country)]
    for x in ordered {
      let date = Calendar.book.day(first, x.day)
      let address = x.location.isEmpty || x.location == x.name ? "" : " · " + x.location
      lines.append(date.label("d MMM yyyy") + "  " + x.clock + "  " + x.name + address)
    }
    return lines.joined(separator: "\n")
  }
  func record(_ previous: Entry?, first: Date, last: Date) throws -> Entry {
    let c = Calendar.book
    let count = c.dateComponents([.day], from: c.day(first), to: c.day(last)).day ?? -1
    guard (0...365).contains(count) else { throw Problem("Seyahat süresi 1–366 gün olmalı.") }
    guard !city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, budget >= 0, !budget.isNaN,
      (1...99).contains(people)
    else { throw Problem("Varış yeri, kişi sayısı ve bütçeyi denetle.") }
    guard
      stops.allSatisfy({
        (0...count).contains($0.day)
          && ($0.type != "Konaklama"
            || (($0.checkOutDay ?? $0.day) >= $0.day && ($0.checkOutDay ?? $0.day) <= count))
          && (0..<1440).contains($0.minute) && $0.cost >= 0
          && !$0.cost.isNaN && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      })
    else {
      throw Problem(
        "Durakların adını, tarihini ve tutarını denetle. Planın dışındaki durakları önce başka bir güne taşı."
      )
    }
    var e = previous ?? Entry(kind: .vacation, title: city)
    e.title = city
    e["destination"] = city
    e.start = c.day(first)
    e.end = c.day(last, 1)
    e.allDay = true
    e["trip.v1"] = String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    return e
  }
}
extension Entry {
  var trip: TripPlan? {
    guard kind == .vacation, let data = fields["trip.v1"]?.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(TripPlan.self, from: data)
  }
}
