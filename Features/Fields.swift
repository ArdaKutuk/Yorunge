import SwiftUI

struct ExtraFields: View {
  @EnvironmentObject var book: BookModel
  @Binding var e: Entry
  func fields(_ keys: String) -> some View {
    ForEach(keys.components(separatedBy: "|"), id: \.self) { key in
      let parts = key.components(separatedBy: "=")
      TextField(parts.last!, text: $e[parts.first!], axis: .vertical)
    }
  }
  func choice(_ title: String, _ key: String, _ labels: [String]) -> some View {
    Picker(title, selection: $e[key]) {
      Text("Seçin").tag("")
      ForEach(labels, id: \.self) { Text($0).tag($0) }
    }
  }
  var body: some View {
    Section {
      switch e.kind {
      case .course, .chapter, .lesson, .resource, .certificate:
        fields(
          "platform=Platform|institution=Kurum|language=Dil|dependencies=Ön koşullar|score=Puan (0–100)|objective=Hedef"
        )
        choice(
          "Kurs durumu", "stage",
          ["Başlanmadı", "Aktif", "Duraklatıldı", "Tamamlandı", "Arşivlendi"])
      case .grammar:
        fields("work=Çalışma|mistakes=Yanlışlar|review=Tekrar durumu|score=Puan (0–100)")
      case .word:
        fields("meaning=Anlamı|example=Örnek cümle")
        choice("Öğrenme", "level", ["Yeni", "Öğreniliyor", "Biliniyor", "Tekrar gerekli", "Usta"])
        if !e["history"].isEmpty {
          Text("Doğru \(Int(e["hits"]) ?? 0) · Yanlış \(Int(e["misses"]) ?? 0)" + e["history"])
        }
      case .listening:
        fields(
          "correct=Doğru|wrong=Yanlış|blank=Boş|total=Toplam soru|sections=Bölüm sonuçları|mistakes=Yanlış türleri|score=Puan (0–100)"
        )
        if let accuracy = Study.accuracy(e) {
          Text("Doğru yanıt oranı %\(accuracy, specifier: "%.1f")")
        }
      case .writing:
        fields(
          "type=Yazı türü|question=Konu veya soru|wordGoal=Kelime hedefi|timeGoal=Süre hedefi (dk)|content=İçerik|coherence=Tutarlılık|vocabulary=Sözcük dağarcığı|grammar=Dil bilgisi|feedback=Geri bildirim|score=Puan (0–100)"
        )
      case .speaking, .reading, .mock: fields("score=Puan (0–100)|mistakes=Yanlışlar")
      case .program:
        choice(
          "Başvuru", "stage",
          [
            "Araştırılıyor", "Uygunluk kontrol ediliyor", "Belgeler hazırlanıyor",
            "Başvuruya hazır", "Başvuruldu", "Sonuç bekleniyor", "Kabul", "Ret", "Arşivlendi",
          ])
        fields(
          "institution=Kurum|type=Başvuru türü|role=Pozisyon veya program|contact=İletişim|country=Ülke|city=Şehir|language=Dil|term=Dönem|fee=Başvuru ücreti|portal=Başvuru bağlantısı|requirements=Koşullar|eligible=Uygunluk"
        )
        Text(e["history"])
        ForEach(book.items.filter { $0.kind == .document }) { doc in
          Toggle(
            doc.title,
            isOn: Binding(
              get: { e.references.contains(doc.id) },
              set: {
                if $0 {
                  e.references.append(doc.id)
                } else {
                  e.references.removeAll { $0 == doc.id }
                }
              }))
        }
      case .exam, .subject, .assignment, .project:
        fields(
          "teacher=Eğitmen|room=Yer|grade=Not (0–100)|weight=Not ağırlığı (%)|prep=Hazırlık gün sayısı|type=Sınav veya teslim türü"
        )
      case .exercise, .set, .measurement, .routine, .workout:
        fields(
          "order=Sıra|weight=Ağırlık (kg)|reps=Tekrar|rest=Dinlenme (sn)|measurement=Ölçüm ve birim"
        )
      case .category:
        Toggle("Bu kategoriyi puanlamanın dışında tut", isOn: $e.excluded)
        Picker("Renk", selection: $e["color"]) {
          Text("Varsayılan").tag("")
          ForEach(AppColors.palette.indices, id: \.self) { i in
            Image(systemName: "circle.fill").foregroundStyle(AppColors.palette[i]).tag(String(i))
          }
        }
      case .vacation:
        fields("destination=Varış yeri")
        ForEach(book.categoryNames, id: \.self) {
          choice($0, "vacationPolicy/" + $0, ["Devam", "Atla", "İleri taşı", "Telafi öner"])
        }
      default: EmptyView()
      }
    }
  }
}
extension String {
  var integers: [Int] {
    split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }.filter {
      (1...10000).contains($0)
    }
  }
}
