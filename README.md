<img src="Docs/Icon.png" alt="Yörünge" width="112">

# Yörünge

Yörünge, günlük planını ve alışkanlıklarını yıllık hedeflerine bağlayan Türkçe bir planlayıcı. Hesap açmadan çevrimdışı kullanabilirsin.

## İndir

| Sistem | İndir | Kurulum |
| --- | --- | --- |
| macOS 14+ • Apple Silicon ve Intel | [Mac için indir (.dmg)](https://github.com/ArdaKutuk/Yorunge/releases/latest/download/Yorunge-macOS.dmg) | DMG’yi aç, Yörünge’yi Applications klasörüne sürükle. |
| Windows 10/11 • .NET Framework 4.8 | [Windows için indir (.exe)](https://github.com/ArdaKutuk/Yorunge/releases/latest/download/Yorunge-Windows.exe) | Dosyayı saklamak istediğin klasöre taşı ve çift tıkla. Kurulum gerekmez. |

Her iki sürümde de yeni gezegen simgesi ve açılış animasyonu var. Mac ana ekranında kapatma, küçültme ve tam ekran düğmeleri tekrar görünüyor.

**Windows 1.2.1** günlük planı, haftalık takibi ve yıllık hedefleri Finans ve Seyahat ekranlarıyla birleştirir. Tutarları TL olarak takip edebilirsin. Seyahat bütçesi için ayrı para birimi seçebilirsin. Mac ile veri eşitleme ve Apple servisleri Windows’ta bulunmaz.

Windows kayıtları bilgisayarında `%LOCALAPPDATA%\Yorunge\Plan.xml` dosyasında şifresiz saklanır. İlk güncellemeden önce uygulamayı kapatıp bu dosyayı yedekle. Tam kart numarası, güvenlik kodu veya banka parolası kaydetme. Kartlar için yalnızca son dört haneyi kullan. İşlemler ve biletler elle takip edilir.

Mac paketi yerel imzalıdır ve Apple noter onayı yoktur. Windows paketi yayıncı sertifikasıyla imzalanmamıştır. İlk açılışta sistem uyarısı görebilirsin. Dosyaların SHA-256 değerleri [sürüm sayfasındaki SHA256SUMS.txt dosyasında](https://github.com/ArdaKutuk/Yorunge/releases/latest).

![Örnek kayıtlarla ana ekran](Docs/Overview.png)

[Açılış animasyonunu izle](Resources/Opening.mp4)

## Mac ve iPhone’da gün, hafta ve yıl

Ana ekrandaki bölüm kartlarına dokunarak ilgili sayfayı aç. Geri döndüğünde son açtığın kart yeşil çerçeve ve onay işareti taşır. Üstteki tepsi simgesi Gelen Kutusu’nu, dişli simgesi Ayarlar’ı açar. Kayıt satırındaki ok, o kaydın işlemlerini gösterir.

**Gün** ekranında Aklımdakiler alanına her görev için bir satır yaz. Saatle başlayan satırlar takvimde o saate, diğerleri tüm güne eklenir. **Planla** ile listeyi kontrol edip kaydet. İlk üç önerisi önceliğe göre sıralanır. Eşit öncelikli işlerde düşük enerji kısa işlere, yüksek enerji uzun işlere ağırlık verir. Takvim saatleri değişmez.

Sağ üstteki ayar düğmesinden alışkanlıkları ve su, okuma, uyku ve odak hedeflerini düzenle. [Hafta](Docs/Week.png) ekranında geçmiş günlerin işaretlerini değiştirebilir, ruh hâli ve enerji kayıtlarını karşılaştırabilirsin.

[Yıl](Docs/Year.png) ekranında bir alan seç. Örneğin, yürüyüş alışkanlığını yıllık 100 gün hedefine bağla. Yürüdüğün günleri işaretledikçe [hedef haritasındaki](Docs/Map.png) halka dolar. İlerleme yüzdesini elle de girebilirsin.

## Finans, seyahat ve gelen kutusu

[Finans](Docs/Finance.png) ekranında banka hesaplarını, kart ekstrelerini ve kredi taksitlerini elle takip edebilirsin. Banka bağlantısı gerekmez.

[Seyahat](Docs/Travel.png) ekranında bilet durumunu ödemeden ayrı işaretle. Otel giriş ve çıkış tarihlerini, gezi duraklarını ve bütçeni kaydet. [Yeni rota keşfet](Docs/Discover.png) kartından 52 çevrimdışı rotayı inceleyebilir veya kendi şehrini yazabilirsin. Rehber, [2018 uluslararası ziyaretçi sıralamasındaki](https://en.wikipedia.org/wiki/List_of_cities_by_international_visitors) ilk 50 şehrin yanı sıra Doha ve Kapadokya’yı içerir.

Mac’te Apple Mail’de iletileri seç. Gelen Kutusu’nda **Mail’den al** ile önizle ve istediklerini göreve dönüştür. İlk kullanımda macOS otomasyon izni isteyebilir.

## İlk kullanım

Yeni bir kurulum [boş ana ekranla](Docs/Welcome.png) açılır. Ana ekrandan ilk görevini ekleyebilir, kendi [JSON planını](Docs/IMPORT.md) önizleyebilir veya **Bölümleri seç** ile ana ekranda gösterilen kartları seçebilirsin. Ad alanını boş bırakabilirsin.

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


## Dağıtım paketleri

Mac’te temiz bir çalışma dizininde `bash Scripts/dmg.sh`, Windows’ta .NET Framework 4.8 ile PowerShell üzerinden `.\Windows\build.ps1` çalıştır. Paketler `Build` klasörüne yazılır. Windows betiği geçici verilerle beş ekranı ve rota keşfini, ödemeleri ve kayıtların yeniden açılmasını sınar.
