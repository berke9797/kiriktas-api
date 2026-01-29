# -*- coding: utf-8 -*-
"""
Configuration module for Turkish VUK Amortization Audit Tool.

Contains:
- Column synonym mappings for normalization
- Required columns definitions
- Confidence thresholds
- Audit parameters
"""

from typing import Dict, List, Set

# =============================================================================
# STANDARD COLUMN NAMES (Output format)
# =============================================================================
STANDARD_COLUMNS = {
    "aciklama": str,           # Asset description
    "alis_tarihi": "datetime", # Purchase date
    "maliyet": float,          # Cost/value
    "kullanilan_faydali_omur": int,    # Applied useful life (years)
    "kullanilan_oran": float,  # Applied depreciation rate (%)
}

REQUIRED_COLUMNS: List[str] = list(STANDARD_COLUMNS.keys())

# =============================================================================
# COLUMN SYNONYM DICTIONARY
# Maps various column names (Turkish/English/variations) to standard names
# Keys are lowercase for case-insensitive matching
# =============================================================================
COLUMN_SYNONYMS: Dict[str, List[str]] = {
    "aciklama": [
        # Turkish variations
        "aciklama", "açıklama", "açiklama", "acıklama",
        "tanim", "tanım", "tanimi", "tanımı",
        "varlik_adi", "varlık_adı", "varlik_ismi", "varlık_ismi",
        "demirbaş", "demirbas", "demirbaş_adı", "demirbas_adi",
        "atik_adi", "atık_adı", "atik", "atık",
        "kiymet", "kıymet", "kiymet_adi", "kıymet_adı",
        "madde", "kalem", "ürün", "urun",
        # English variations
        "description", "desc", "asset_description", "asset_name",
        "name", "item", "item_name", "item_description",
        "fixed_asset", "asset", "asset_desc",
    ],
    "alis_tarihi": [
        # Turkish variations
        "alis_tarihi", "alış_tarihi", "aliş_tarihi", "alıs_tarihi",
        "satin_alma_tarihi", "satın_alma_tarihi", "satinalma_tarihi",
        "kayit_tarihi", "kayıt_tarihi",
        "aktif_tarihi", "aktifleştirme_tarihi", "aktiflesme_tarihi",
        "edinim_tarihi", "edinme_tarihi",
        "tarih", "fatura_tarihi",
        # English variations
        "purchase_date", "date", "acquisition_date", "acquired_date",
        "buy_date", "bought_date", "asset_date", "entry_date",
        "registration_date", "activation_date",
    ],
    "maliyet": [
        # Turkish variations
        "maliyet", "aliş_bedeli", "alis_bedeli", "alış_bedeli",
        "satin_alma_bedeli", "satın_alma_bedeli", "satinalma_bedeli",
        "deger", "değer", "tutar", "bedel",
        "aktif_degeri", "aktif_değeri",
        "kayitli_deger", "kayıtlı_değer",
        "brut_deger", "brüt_değer", "brut_tutar", "brüt_tutar",
        # English variations
        "cost", "value", "amount", "purchase_price", "price",
        "acquisition_cost", "asset_value", "book_value",
        "gross_value", "original_cost",
    ],
    "kullanilan_faydali_omur": [
        # Turkish variations
        "kullanilan_faydali_omur", "kullanılan_faydalı_ömür",
        "kullanilan_omur", "kullanılan_ömür",
        "faydali_omur", "faydalı_ömür", "faydali_omur_yil",
        "omur", "ömür", "omur_yil", "ömür_yıl",
        "ekonomik_omur", "ekonomik_ömür",
        "sure", "süre", "amortisman_suresi", "amortisman_süresi",
        "yil", "yıl", "kullanim_suresi", "kullanım_süresi",
        "uygulanan_omur", "uygulanan_ömür",
        # English variations
        "useful_life", "applied_useful_life", "life_years",
        "depreciation_years", "economic_life", "years",
        "useful_life_years", "asset_life", "lifespan",
    ],
    "kullanilan_oran": [
        # Turkish variations
        "kullanilan_oran", "kullanılan_oran",
        "amortisman_orani", "amortisman_oranı",
        "oran", "yuzde", "yüzde",
        "normal_oran", "uygulanan_oran",
        "itfa_orani", "itfa_oranı",
        "yillik_oran", "yıllık_oran",
        "yillik_amortisman", "yıllık_amortisman",
        "amortisman", "amortisman_yuzdesi", "amortisman_yüzdesi",
        # English variations
        "applied_rate", "rate", "depreciation_rate",
        "percentage", "pct", "annual_rate",
        "amortization_rate", "depr_rate",
    ],
}

# =============================================================================
# AUDIT CONFIGURATION
# =============================================================================

# Minimum confidence score to auto-classify (below this = "İNCELE")
CONFIDENCE_THRESHOLD: float = 85.0

# Minimum fuzzy match score for keyword matching
MIN_FUZZY_SCORE: float = 80.0

# Tolerance for rate comparison (percentage points)
# e.g., 0.5 means 20% vs 20.5% is considered equal
RATE_TOLERANCE: float = 0.5

# Tolerance for useful life comparison (years)
# e.g., 0 means exact match required
LIFE_TOLERANCE: int = 0

# =============================================================================
# OUTPUT SHEET NAMES
# =============================================================================
OUTPUT_SHEET_HATALI: str = "HATALI"      # Incorrect/non-compliant
OUTPUT_SHEET_UYUMLU: str = "UYUMLU"      # Compliant
OUTPUT_SHEET_INCELE: str = "INCELE"      # Needs manual review

# =============================================================================
# OUTPUT COLUMN NAMES
# =============================================================================
OUTPUT_COLUMNS = [
    "satir_no",                    # Row number in original file
    "aciklama",                    # Asset description
    "alis_tarihi",                 # Purchase date
    "maliyet",                     # Cost
    "kullanilan_faydali_omur",     # Applied useful life
    "kullanilan_oran",             # Applied rate
    "eslesen_sinif",               # Matched VUK class
    "beklenen_faydali_omur",       # Expected useful life per VUK
    "beklenen_oran",               # Expected rate per VUK
    "esleme_guven_skoru",          # Classification confidence score
    "esleme_aciklamasi",           # How/why it was classified
    "omur_uyumu",                  # Life match (Evet/Hayır)
    "oran_uyumu",                  # Rate match (Evet/Hayır)
    "sonuc",                       # Result (HATALI/UYUMLU/İNCELE)
    "denetim_notu",                # Audit note explaining the result
]

# =============================================================================
# HEADER DETECTION
# =============================================================================
# Maximum rows to scan when auto-detecting header row
MAX_HEADER_SCAN_ROWS: int = 20

# Minimum number of required columns that must be found in a row
# for it to be considered a header row
MIN_HEADER_COLUMNS_MATCH: int = 3

# =============================================================================
# FILE PATHS (relative to tool root)
# =============================================================================
DEFAULT_RULES_FILE: str = "templates/rules_amortisman.xlsx"
DEFAULT_OUTPUT_DIR: str = "output"
DEFAULT_OUTPUT_FILE: str = "report_out.xlsx"
