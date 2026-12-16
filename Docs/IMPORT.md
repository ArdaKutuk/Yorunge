# JSON dosyasından plan aktarma

**Ayarlar → Veri yönetimi → Dosyadan plan aktar** bölümünde **Dosya seç** düğmesine basın. Önizlemede kayıtları ve takvim uyarılarını inceleyin. Yalnızca **yeni kaydı içe aktar** düğmesine bastığınızda ekleme yapılır. Uyarılar saatleri otomatik değiştirmez.

## Örnek dosya

Aşağıdaki örneği UTF-8 kodlu bir `.json` dosyasına kaydedebilirsiniz. Örnekteki çalışma saatini kendi takviminize göre değiştirin.

```json
[
  {"key": "kurs-1", "kind": "Kurs", "title": "Fotoğrafçılık"},
  {
    "key": "kurs-1-okuma",
    "kind": "Çalışma",
    "title": "Işık ve kompozisyon",
    "parent": "kurs-1",
    "category": "Öğrenme",
    "date": "2030-02-21T17:30:00Z",
    "minutes": 45
  },
  {"key": "liste-1", "kind": "Görev", "title": "Kitap seç"}
]
```

## Alanlar

| Alan | Beklenen değer |
| --- | --- |
| `key` | Zorunlu, boş olmayan benzersiz metin. En fazla 256 UTF-8 baytı. Ayrı dosyalarda da aynı kayıt için aynı anahtarı kullanın. |
| `kind` | Zorunlu, uygulamadaki tür adı. Örneğin `Görev`, `Etkinlik`, `Not`, `Kurs`, `Çalışma` veya `Kelime`. Finans ve odak oturumları kapsam dışıdır. |
| `title` | Zorunlu, boş olmayan başlık. |
| `date` | ISO 8601 başlangıç zamanı. Saniye ve UTC farkı gereklidir. `Z` veya `+02:00` gibi bir fark kullanın. Proje ve başvuru için son tarihtir. |
| `minutes` | Başlangıç tarihi olan kayıtların süresi. Negatif olmayan tam sayı. |
| `zone` | İsteğe bağlı IANA saat dilimi adı. Anı belirleyen değer `date` içindeki UTC farkıdır. |
| `parent` | Aynı dosyadaki üst kaydın `key` değeri. Döngüsel bağlantı kurulamaz. |
| `category`, `notes`, `link` | İsteğe bağlı kategori, notlar ve HTTP veya HTTPS bağlantısı. |
| `fields` | Metin değerli ek alanlar. Kelime için `{"meaning":"anlam","example":"örnek"}` biçimini kullanın. `meaning` zorunludur. Diğer desteklenen anahtarlar `question`, `wordGoal`, `timeGoal`, `score`, `correct`, `wrong`, `blank`, `total`, `objective` ve `place`. |

Bir dosya en fazla 8 MiB ve 2.000 kayıt içerebilir. Dosyada yinelenen anahtar veya geçersiz bir kayıt varsa planı düzeltip yeniden seçin. Mevcut ve silinmiş kayıtlar atlanır. Aynı anahtarı yeniden kullanmak kayıtları güncellemez. Silinen üst kayıtlara bağlı yeni öğeler de atlanır.

JSON dosyaları düz metindir. Kendi planlarınızı ve yedeklerinizi kaynak kod klasörünün dışında tutun.
