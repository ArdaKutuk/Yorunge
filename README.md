<img src="Docs/Icon.png" alt="Yörünge" width="112">

# Yörünge

Yörünge, günlük planını ve alışkanlıklarını yıllık hedeflerine bağlayan Türkçe bir SwiftUI uygulaması. macOS ve iPhone için ortak bir veri modeli kullanır. Hesap açmadan, çevrimdışı başlayabilirsin.

![Örnek kayıtlarla ana ekran](Docs/Overview.png)

[Açılış animasyonunu izle](Resources/Opening.mp4)

## Gün, hafta ve yıl

**Gün** ekranında Aklımdakiler alanına her görev için bir satır yaz. Saatle başlayan satırlar takvimde o saate, diğerleri tüm güne eklenir. **Planla** ile listeyi kontrol edip kaydet. İlk üç önerisi önceliğe göre sıralanır. Eşit öncelikli işlerde düşük enerji kısa işlere, yüksek enerji uzun işlere ağırlık verir. Takvim saatleri değişmez.

Sağ üstteki ayar düğmesinden alışkanlıkları ve su, okuma, uyku ve odak hedeflerini düzenle. [Hafta](Docs/Week.png) ekranında geçmiş günlerin işaretlerini değiştirebilir, ruh hâli ve enerji kayıtlarını karşılaştırabilirsin.

[Yıl](Docs/Year.png) ekranında bir alan seç. Örneğin, yürüyüş alışkanlığını yıllık 100 gün hedefine bağla. Yürüdüğün günleri işaretledikçe [hedef haritasındaki](Docs/Map.png) halka dolar. İlerleme yüzdesini elle de girebilirsin.

## İlk kullanım

Yeni bir kurulum [boş ana ekranla](Docs/Welcome.png) açılır. Ana ekrandan ilk görevini ekleyebilir, kendi [JSON planını](Docs/IMPORT.md) önizleyebilir veya **Bölümleri seç** ile menüyü düzenleyebilirsin. Ad alanını boş bırakabilirsin.

- Takvimde tekrarlayan görevleri ve etkinlikleri planla. Gün içindeki boş saatler için öneri al.
- Notlarını kaydet, odak sayacını kullan ve tamamladığın işleri incele.
- Kurs, dil çalışması, ders, başvuru, spor ve finans bölümlerini ihtiyacına göre aç. Bir bölümü gizlemek kayıtları silmez.
- **Ayarlar → Veri yönetimi** üzerinden şifreli yedek al ve PDF raporları oluştur.

## Mac’te çalıştırma

macOS 14 veya üzeri, Swift 6 araç zinciri ve uyumlu macOS SDK’sı gerekir. Uygulama üçüncü taraf Swift paketlerine ihtiyaç duymaz. Proje kökünde şu komutları çalıştırabilirsin.

```sh
bash Scripts/build.sh
open Build/Yörünge.app
```

Betik çalışan Mac’in mimarisi için yerel imzalı bir uygulama üretir. SDK seçimini değiştirmek için `SDKROOT` ayarlanabilir. Hazır simge ve video projeye dahildir. Görselleri yeniden üretmek istersen `Scripts/media.sh` dosyası clang, ffmpeg, sips ve iconutil kullanır.

## Xcode

`Yorunge.xcodeproj` dosyasını aç. Mac için **YorungeMac**, iOS 17 ve üzeri için **YorungePhone** şemasını seç. Fiziksel cihazda projenin `YORUNGE_ID` değerini benzersiz bir paket kimliğiyle değiştir ve ilgili hedeflere kendi imzalama takımını ata. Kimliğin değişmesi farklı bir yerel veri klasörü açar.

Debug ve Release yerel depolamayı kullanır. İsteğe bağlı Cloud yapılandırması için geliştirici hesabında uygulama ve uzantı yetkileri, iCloud kapsayıcısı, bildirimler ve App Group ayrıca ayarlanmalıdır. iPhone, widget, cihaz izinleri ve cihazlar arası eşzamanlama fiziksel cihazlarda doğrulanmayı bekliyor.

## Katkı ve testler

```sh
bash Scripts/test.sh
bash Scripts/build.sh
bash Scripts/smoke.sh
```

İlk betik alan mantığı ve depolama testlerini çalıştırır. Son betik oturum açılmış bir Mac’te geçici verilerle ekranları çizer ve paketteki videoyu sınar. README görseli bu betiğin örnek kayıtlarından oluşturulmuştur. Örnekler uygulamaya yüklenmez.

Uygulama kaynakları **App**, **Features**, **SharedUI**, **Domain**, **Data**, **Core** ve **Widgets** klasörlerindedir. Yeni kaynak dosyaları veya hedefler eklediğinde proje tanımını `python3 Scripts/project.py` ile yenile. İzin açıklamaları ve plist dosyaları için `python3 Scripts/config.py` kullan. Bu komutlar üretilen dosyalardaki elle yapılmış değişikliklerin üzerine yazar.

## Veri saklama

Standart Mac derlemesi verileri kullanıcının Application Support dizinindeki paket kimliği klasöründe saklar. Apple Takvim bağlantısı ve bildirimler isteğe bağlıdır. Şifreli `.yorunge` yedeklerinin parolası kurtarılamaz. Parolasız PDF raporları ve JSON dosyaları düz metin içerir. Kişisel dosyaları, imza anahtarlarını ve yerel yapılandırmayı kaynak ağacından ayrı tut.

