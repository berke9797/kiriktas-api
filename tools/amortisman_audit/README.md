# Turkish VUK Amortization Audit Tool

Türk Vergi Usul Kanunu (VUK) uyumlu amortisman denetim aracı.

Sabit kıymetlerin (ATİK/demirbaş) amortisman süreleri ve oranlarının VUK kurallarına uygunluğunu otomatik olarak denetler.

## Özellikler

- **Akıllı Excel Normalizasyonu**: Farklı formatlardaki müşteri Excel dosyalarını otomatik olarak tanır
- **Otomatik Başlık Tespiti**: Başlık satırını otomatik bulur (ilk 20 satırda arar)
- **Fuzzy Matching ile Sınıflandırma**: Varlık açıklamalarını VUK sınıflarına eşleştirir
- **Güven Skoru**: Eşleşme güveni düşükse (%85 altı) "İNCELE" olarak işaretler
- **Asla Tahmin Etmez**: Belirsiz durumlarda manuel inceleme talep eder
- **Detaylı Denetim İzi**: Her satır için neden o şekilde sınıflandırıldığını açıklar

## Kurulum

```bash
# 1. Bağımlılıkları yükleyin
pip install -r requirements.txt

# 2. Şablonları oluşturun (ilk kullanımda)
python create_templates.py
```

## Kullanım

### Temel Kullanım

```bash
python run_audit.py <excel_dosyasi.xlsx>
```

### Örnek

```bash
# Örnek şablonlarla test
python run_audit.py templates/company_assets.xlsx

# Farklı formatlı müşteri dosyasıyla test
python run_audit.py templates/example_client_format.xlsx

# Özel kurallar ve çıktı dosyası ile
python run_audit.py veriler.xlsx --rules ozel_kurallar.xlsx --output rapor.xlsx
```

### Komut Satırı Seçenekleri

```
python run_audit.py <giris_dosyasi> [seçenekler]

Argümanlar:
  giris_dosyasi          Şirket varlık listesi Excel dosyası

Seçenekler:
  --rules, -r DOSYA      VUK kurallar dosyası (varsayılan: templates/rules_amortisman.xlsx)
  --output, -o DOSYA     Çıktı raporu dosya yolu (varsayılan: output/report_YYYYMMDD_HHMMSS.xlsx)
  --sheet, -s SAYFA      Okunacak Excel sayfası adı (varsayılan: ilk sayfa)
  --verbose, -v          Detaylı çıktı göster
```

## Giriş Dosyası Formatı

Araç, farklı sütun adlarını otomatik olarak tanır. Aşağıdaki sütunlar **zorunludur**:

| Standart Ad | Kabul Edilen Alternatifler |
|-------------|---------------------------|
| `aciklama` | açıklama, tanım, varlık_adı, demirbaş, description, asset_name... |
| `alis_tarihi` | alış_tarihi, satın_alma_tarihi, purchase_date, date... |
| `maliyet` | alış_bedeli, değer, tutar, cost, value, amount... |
| `kullanilan_faydali_omur` | faydalı_ömür, ekonomik_ömür, useful_life, years... |
| `kullanilan_oran` | amortisman_oranı, oran, rate, depreciation_rate... |

### Desteklenen Formatlar

- Başlık satırı herhangi bir satırda olabilir (ilk 20 satırda aranır)
- Türkçe sayı formatı desteklenir (1.234,56)
- Tarih formatları otomatik tanınır
- Yüzde değerleri hem ondalık (0.25) hem tam sayı (25) olarak kabul edilir

## Kurallar Dosyası

`rules_amortisman.xlsx` iki sayfa içerir:

### VUK_LISTE Sayfası

VUK'a göre varlık sınıfları ve amortisman kuralları:

| asset_class | useful_life_years | normal_rate |
|-------------|-------------------|-------------|
| Bilgisayar | 4 | 25.0 |
| Binek Otomobil | 5 | 20.0 |
| Ofis Mobilyası | 10 | 10.0 |
| ... | ... | ... |

### MAP Sayfası

Anahtar kelimelerden varlık sınıflarına eşleşme:

| keyword | asset_class | priority |
|---------|-------------|----------|
| laptop | Dizüstü Bilgisayar | 100 |
| bilgisayar | Bilgisayar | 90 |
| masa | Masa | 100 |
| ... | ... | ... |

`priority` değeri, aynı açıklamada birden fazla eşleşme olduğunda hangisinin seçileceğini belirler (yüksek değer öncelikli).

## Çıktı Raporu

Çıktı Excel dosyası üç sayfa içerir:

### HATALI Sayfası (Kırmızı)
VUK kurallarına **uyumsuz** varlıklar. Uygulanan ömür veya oran, beklenen değerlerle eşleşmiyor.

### UYUMLU Sayfası (Yeşil)
VUK kurallarına **uygun** varlıklar. Tüm değerler doğru.

### INCELE Sayfası (Turuncu)
**Manuel inceleme** gereken varlıklar:
- Güven skoru %85'in altında
- Belirsiz sınıflandırma
- Eksik veri

### Çıktı Sütunları

| Sütun | Açıklama |
|-------|----------|
| satir_no | Orijinal dosyadaki satır numarası |
| aciklama | Varlık açıklaması |
| alis_tarihi | Alış tarihi |
| maliyet | Maliyet değeri |
| kullanilan_faydali_omur | Uygulanan faydalı ömür (yıl) |
| kullanilan_oran | Uygulanan amortisman oranı (%) |
| eslesen_sinif | Eşleşen VUK varlık sınıfı |
| beklenen_faydali_omur | VUK'a göre beklenen faydalı ömür |
| beklenen_oran | VUK'a göre beklenen amortisman oranı |
| esleme_guven_skoru | Sınıflandırma güven skoru (0-100) |
| esleme_aciklamasi | Nasıl sınıflandırıldığının açıklaması |
| omur_uyumu | Faydalı ömür uyumu (Evet/Hayır/Belirsiz) |
| oran_uyumu | Oran uyumu (Evet/Hayır/Belirsiz) |
| sonuc | Nihai sonuç (HATALI/UYUMLU/İNCELE) |
| denetim_notu | Denetim açıklaması |

## Dosya Yapısı

```
tools/amortisman_audit/
├── README.md                 # Bu dosya
├── requirements.txt          # Python bağımlılıkları
├── run_audit.py             # Ana çalıştırma betiği
├── create_templates.py      # Şablon oluşturma betiği
├── src/
│   ├── __init__.py
│   ├── config.py            # Yapılandırma ve sabitler
│   ├── normalizer.py        # Excel normalizasyon katmanı
│   ├── classifier.py        # Varlık sınıflandırma
│   └── auditor.py           # Denetim motoru
├── templates/
│   ├── rules_amortisman.xlsx    # VUK kuralları şablonu
│   ├── company_assets.xlsx      # Örnek varlık listesi
│   └── example_client_format.xlsx  # Farklı format örneği
└── output/
    └── report_*.xlsx        # Oluşturulan raporlar
```

## Yapılandırma

`src/config.py` dosyasında ayarlanabilir parametreler:

```python
# Minimum güven skoru (altında "İNCELE" olarak işaretlenir)
CONFIDENCE_THRESHOLD = 85.0

# Fuzzy eşleşme minimum skoru
MIN_FUZZY_SCORE = 80.0

# Oran karşılaştırma toleransı (yüzde puanı)
RATE_TOLERANCE = 0.5

# Faydalı ömür karşılaştırma toleransı (yıl)
LIFE_TOLERANCE = 0
```

## Hata Mesajları

### "Zorunlu sütunlar bulunamadı"
Excel dosyasında gerekli sütunlardan biri veya daha fazlası eksik. Sütun adlarının doğru olduğundan emin olun.

### "Başlık satırı bulunamadı"
İlk 20 satırda geçerli bir başlık satırı tespit edilemedi. En az 3 gerekli sütunun eşleşmesi gerekiyor.

### "Kurallar dosyası bulunamadı"
`rules_amortisman.xlsx` dosyası belirtilen konumda yok. `--rules` parametresi ile doğru yolu belirtin veya `create_templates.py` çalıştırın.

## Lisans

Bu araç Kiriktas API projesinin bir parçasıdır.

## İletişim

Sorular ve öneriler için GitHub issues kullanın.
