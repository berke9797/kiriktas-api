# Faydalı Ömür Kontrol Aracı (Useful Life Audit Tool)

VUK'a göre sabit kıymetlerin faydalı ömür (Süre) değerlerini kontrol eden MVP araç.

## Kurulum

```bash
# Bağımlılıkları yükle
pip install -r requirements.txt

# Kurallar dosyasını oluştur (ilk kullanımda)
python create_rules.py
```

## Kullanım

```bash
python run.py --in <giris_dosyasi.xlsx> --out <cikti_dosyasi.xlsx>
```

### Örnekler

```bash
# Temel kullanım
python run.py --in sample_input.xlsx --out output/report_out.xlsx

# Özel kurallar dosyası ile
python run.py --in company_assets.xlsx --rules my_rules.xlsx --out report.xlsx
```

### Komut Satırı Seçenekleri

| Parametre | Zorunlu | Açıklama |
|-----------|---------|----------|
| `--in` | Evet | Giriş Excel dosyası (.xls veya .xlsx) |
| `--out` | Hayır | Çıktı raporu (varsayılan: output/report_out.xlsx) |
| `--rules` | Hayır | Kurallar dosyası (varsayılan: rules_amortisman.xlsx) |

## Giriş Dosyası Formatı

Giriş Excel dosyası en az şu sütunları içermelidir:

| Sütun | Kabul Edilen İsimler |
|-------|---------------------|
| Açıklama | AÇIKLAMA, açıklama, tanım, varlık_adı, description, asset_name... |
| Süre | Süre, süre, faydali_omur, ömür, yıl, useful_life, years... |

**Özellikler:**
- Başlık satırı otomatik bulunur (ilk 20 satırda aranır)
- Sayfa otomatik seçilir
- .xls ve .xlsx formatları desteklenir

## Kurallar Dosyası

`rules_amortisman.xlsx` iki sayfa içerir:

### VUK_LISTE Sayfası

| sinif | faydali_omur_yil |
|-------|------------------|
| Bilgisayar | 4 |
| Binek Otomobil | 5 |
| Ofis Mobilyasi | 10 |

### MAP Sayfası

| keyword | sinif | priority |
|---------|-------|----------|
| laptop | Dizustu Bilgisayar | 100 |
| bilgisayar | Bilgisayar | 90 |
| masa | Masa | 100 |

**priority:** Aynı açıklamada birden fazla eşleşme olduğunda hangisinin seçileceğini belirler.

## Çıktı Raporu

Çıktı Excel dosyası üç sayfa içerir:

| Sayfa | Açıklama |
|-------|----------|
| HATALI | VUK'a uyumsuz - uygulanan süre beklenen ile eşleşmiyor |
| UYUMLU | VUK'a uygun - süre doğru |
| INCELE | Manuel inceleme gerekli - düşük güven veya eşleşme yok |

### Eklenen Sütunlar

| Sütun | Açıklama |
|-------|----------|
| vuk_sinif | Eşleşen VUK sınıfı |
| beklenen_faydali_omur | VUK'a göre beklenen süre (yıl) |
| guven_skoru | Eşleşme güven skoru (0-100) |
| eslesme_turu | keyword / fuzzy / none |
| eslesen_keyword | Eşleşen anahtar kelime |
| aciklama_gerekcesi | Türkçe açıklama |
| sonuc | HATALI / UYUMLU / INCELE |
| denetim_notu | Denetim sonucu açıklaması |

## Eşleşme Mantığı

1. **Anahtar kelime eşleşmesi** (keyword): Açıklamada anahtar kelime doğrudan geçiyor
2. **Bulanık eşleşme** (fuzzy): RapidFuzz ile benzerlik skoru ≥ %80
3. **Eşleşme yok** (none): Hiçbir eşleşme bulunamadı

### Karar Kuralları

- Güven skoru < %85 → **INCELE** (tahmin yapılmaz)
- Eşleşme yok → **INCELE**
- Süre = Beklenen süre → **UYUMLU**
- Süre ≠ Beklenen süre → **HATALI**

## Dosya Yapısı

```
tools/amortisman_omur_kontrol/
├── README.md              # Bu dosya
├── requirements.txt       # Bağımlılıklar
├── run.py                 # Ana çalıştırma betiği
├── create_rules.py        # Kurallar şablonu oluşturucu
├── rules_amortisman.xlsx  # VUK kuralları
├── sample_input.xlsx      # Örnek giriş dosyası
└── output/
    └── report_out.xlsx    # Oluşturulan rapor
```

## Örnek Çalıştırma

```bash
# Kuralları oluştur
python create_rules.py

# Örnek dosya ile test et
python run.py --in sample_input.xlsx --out output/report_out.xlsx
```

Çıktı:
```
════════════════════════════════════════════════════════════
SONUC OZETI
════════════════════════════════════════════════════════════
Toplam: 16
  HATALI: 6 (37.5%)
  UYUMLU: 7 (43.8%)
  INCELE: 3 (18.8%)
════════════════════════════════════════════════════════════
```
