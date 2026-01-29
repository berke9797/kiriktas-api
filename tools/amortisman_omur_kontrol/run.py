#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Turkish VUK Useful Life (Faydali Omur) Audit Tool
=================================================

MVP tool that checks if applied useful life (Süre) matches VUK rules.

Usage:
    python run.py --in <input.xlsx> --out <output.xlsx>

Example:
    python run.py --in company_assets.xlsx --out output/report_out.xlsx
"""

import argparse
import re
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple
from dataclasses import dataclass

import pandas as pd
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils.dataframe import dataframe_to_rows
from rapidfuzz import fuzz

# =============================================================================
# CONFIGURATION
# =============================================================================
CONFIDENCE_THRESHOLD = 85.0
MIN_FUZZY_SCORE = 80.0
MAX_HEADER_SCAN_ROWS = 20
MIN_HEADER_MATCH = 2

# Column synonyms for AÇIKLAMA
ACIKLAMA_SYNONYMS = [
    'aciklama', 'açıklama', 'açiklama', 'tanim', 'tanım', 'tanimi',
    'varlik_adi', 'varlık_adı', 'demirbaş', 'demirbas', 'atik_adi',
    'kiymet', 'kıymet', 'madde', 'kalem', 'ürün', 'urun',
    'description', 'desc', 'asset_description', 'asset_name', 'name', 'item',
]

# Column synonyms for Süre (useful life)
SURE_SYNONYMS = [
    'sure', 'süre', 'faydali_omur', 'faydalı_ömür', 'omur', 'ömür',
    'yil', 'yıl', 'ekonomik_omur', 'ekonomik_ömür', 'kullanim_suresi',
    'kullanım_süresi', 'amortisman_suresi', 'amortisman_süresi',
    'useful_life', 'life_years', 'years', 'depreciation_years',
]


# =============================================================================
# DATA CLASSES
# =============================================================================
@dataclass
class VUKClass:
    sinif: str
    faydali_omur_yil: int


@dataclass
class KeywordMapping:
    keyword: str
    sinif: str
    priority: int


@dataclass
class ClassificationResult:
    vuk_sinif: Optional[str]
    beklenen_faydali_omur: Optional[int]
    guven_skoru: float
    eslesme_turu: str  # 'keyword', 'fuzzy', 'none'
    eslesen_keyword: Optional[str]
    aciklama_gerekcesi: str


# =============================================================================
# HELPER FUNCTIONS
# =============================================================================
def normalize_text(text: str) -> str:
    """Normalize text for matching."""
    if not text:
        return ''
    text = str(text).lower().strip()
    text = re.sub(r'\s+', ' ', text)
    return text


def normalize_column_name(name) -> str:
    """Normalize column name for matching."""
    if name is None or pd.isna(name):
        return ''
    name = str(name).strip().lower()
    name = re.sub(r'[\s\-\.]+', '_', name)
    name = re.sub(r'[^\w\u00e7\u011f\u0131\u00f6\u015f\u00fc]', '', name)
    name = re.sub(r'_+', '_', name).strip('_')
    return name


def match_column(col_name: str, synonyms: List[str]) -> bool:
    """Check if column name matches any synonym."""
    normalized = normalize_column_name(col_name)
    if not normalized:
        return False
    for syn in synonyms:
        syn_norm = normalize_column_name(syn)
        if syn_norm and (syn_norm in normalized or normalized in syn_norm):
            return True
    return False


# =============================================================================
# EXCEL DETECTION & NORMALIZATION
# =============================================================================
def detect_sheet_and_header(file_path: Path) -> Tuple[str, int, Dict[str, int]]:
    """
    Auto-detect the best sheet and header row.

    Returns:
        (sheet_name, header_row, column_indices)
        column_indices = {'aciklama': col_idx, 'sure': col_idx}
    """
    # Determine engine based on file extension
    if file_path.suffix.lower() == '.xls':
        engine = 'xlrd'
    else:
        engine = 'openpyxl'

    # Get all sheet names
    xl = pd.ExcelFile(file_path, engine=engine)
    sheet_names = xl.sheet_names

    best_match = None
    best_score = 0

    for sheet_name in sheet_names:
        # Read first rows to find header
        df_raw = pd.read_excel(
            file_path,
            sheet_name=sheet_name,
            header=None,
            nrows=MAX_HEADER_SCAN_ROWS,
            engine=engine
        )

        for row_idx in range(min(MAX_HEADER_SCAN_ROWS, len(df_raw))):
            row = df_raw.iloc[row_idx]

            aciklama_idx = None
            sure_idx = None

            for col_idx, cell_value in enumerate(row):
                if cell_value is None or pd.isna(cell_value):
                    continue
                cell_str = str(cell_value)

                if aciklama_idx is None and match_column(cell_str, ACIKLAMA_SYNONYMS):
                    aciklama_idx = col_idx
                if sure_idx is None and match_column(cell_str, SURE_SYNONYMS):
                    sure_idx = col_idx

            # Score this row
            score = 0
            if aciklama_idx is not None:
                score += 1
            if sure_idx is not None:
                score += 1

            if score > best_score:
                best_score = score
                best_match = (sheet_name, row_idx, {'aciklama': aciklama_idx, 'sure': sure_idx})

    xl.close()

    if best_match is None or best_score < MIN_HEADER_MATCH:
        raise ValueError(
            f"Baslik satiri bulunamadi. En az AÇIKLAMA ve Süre sutunlari gerekli.\n"
            f"Aranan sutunlar:\n"
            f"  AÇIKLAMA: {ACIKLAMA_SYNONYMS[:5]}...\n"
            f"  Süre: {SURE_SYNONYMS[:5]}..."
        )

    sheet_name, header_row, col_indices = best_match

    if col_indices['aciklama'] is None:
        raise ValueError("AÇIKLAMA sutunu bulunamadi!")
    if col_indices['sure'] is None:
        raise ValueError("Süre sutunu bulunamadi!")

    return best_match


def load_input_data(file_path: Path) -> Tuple[pd.DataFrame, str, int]:
    """
    Load and normalize input Excel file.

    Returns:
        (normalized_df, sheet_name, header_row)
    """
    sheet_name, header_row, col_indices = detect_sheet_and_header(file_path)

    # Determine engine
    if file_path.suffix.lower() == '.xls':
        engine = 'xlrd'
    else:
        engine = 'openpyxl'

    # Read full data
    df = pd.read_excel(
        file_path,
        sheet_name=sheet_name,
        header=header_row,
        engine=engine
    )

    # Get original column names
    original_aciklama_col = df.columns[col_indices['aciklama']]
    original_sure_col = df.columns[col_indices['sure']]

    # Create normalized dataframe keeping all original columns
    df_result = df.copy()

    # Add normalized columns
    df_result['_aciklama'] = df[original_aciklama_col].astype(str).str.strip()
    df_result['_sure'] = pd.to_numeric(df[original_sure_col], errors='coerce')

    # Add row number (Excel row)
    df_result['_satir_no'] = range(header_row + 2, header_row + 2 + len(df))

    # Remove empty rows
    df_result = df_result[df_result['_aciklama'].notna() & (df_result['_aciklama'] != '') & (df_result['_aciklama'] != 'nan')]
    df_result = df_result.reset_index(drop=True)

    return df_result, sheet_name, header_row


# =============================================================================
# RULES LOADING
# =============================================================================
def load_rules(rules_path: Path) -> Tuple[Dict[str, VUKClass], List[KeywordMapping]]:
    """Load VUK rules from Excel file."""
    if not rules_path.exists():
        raise FileNotFoundError(f"Kurallar dosyasi bulunamadi: {rules_path}")

    # Load VUK_LISTE
    df_vuk = pd.read_excel(rules_path, sheet_name='VUK_LISTE', engine='openpyxl')

    if 'sinif' not in df_vuk.columns or 'faydali_omur_yil' not in df_vuk.columns:
        raise ValueError("VUK_LISTE sayfasinda 'sinif' ve 'faydali_omur_yil' sutunlari gerekli")

    vuk_classes = {}
    for _, row in df_vuk.iterrows():
        sinif = str(row['sinif']).strip()
        if sinif and sinif != 'nan':
            vuk_classes[sinif.lower()] = VUKClass(
                sinif=sinif,
                faydali_omur_yil=int(row['faydali_omur_yil'])
            )

    # Load MAP
    df_map = pd.read_excel(rules_path, sheet_name='MAP', engine='openpyxl')

    if 'keyword' not in df_map.columns or 'sinif' not in df_map.columns:
        raise ValueError("MAP sayfasinda 'keyword' ve 'sinif' sutunlari gerekli")

    mappings = []
    for _, row in df_map.iterrows():
        keyword = str(row['keyword']).strip()
        sinif = str(row['sinif']).strip()
        priority = int(row.get('priority', 0)) if pd.notna(row.get('priority')) else 0

        if keyword and keyword != 'nan' and sinif and sinif != 'nan':
            mappings.append(KeywordMapping(
                keyword=keyword.lower(),
                sinif=sinif,
                priority=priority
            ))

    # Sort by priority (highest first)
    mappings.sort(key=lambda x: x.priority, reverse=True)

    return vuk_classes, mappings


# =============================================================================
# CLASSIFICATION
# =============================================================================
def classify_asset(
    description: str,
    vuk_classes: Dict[str, VUKClass],
    mappings: List[KeywordMapping]
) -> ClassificationResult:
    """Classify an asset based on its description."""

    if not description or not description.strip():
        return ClassificationResult(
            vuk_sinif=None,
            beklenen_faydali_omur=None,
            guven_skoru=0.0,
            eslesme_turu='none',
            eslesen_keyword=None,
            aciklama_gerekcesi="Bos aciklama - siniflandirma yapilamaz"
        )

    desc_normalized = normalize_text(description)

    # 1. Try keyword inclusion match (highest priority wins)
    keyword_matches = []
    for mapping in mappings:
        if mapping.keyword in desc_normalized:
            keyword_matches.append((mapping, 100.0))

    if keyword_matches:
        # Take highest priority match
        best_mapping, score = keyword_matches[0]

        # Check for ambiguity
        if len(keyword_matches) >= 2:
            second_mapping = keyword_matches[1][0]
            if second_mapping.sinif.lower() != best_mapping.sinif.lower():
                if second_mapping.priority >= best_mapping.priority * 0.9:
                    return ClassificationResult(
                        vuk_sinif=None,
                        beklenen_faydali_omur=None,
                        guven_skoru=score,
                        eslesme_turu='none',
                        eslesen_keyword=None,
                        aciklama_gerekcesi=(
                            f"Belirsizlik: '{best_mapping.keyword}' -> {best_mapping.sinif} ile "
                            f"'{second_mapping.keyword}' -> {second_mapping.sinif} cakisiyor"
                        )
                    )

        # Get VUK class
        vuk_key = best_mapping.sinif.lower()
        if vuk_key in vuk_classes:
            vuk_class = vuk_classes[vuk_key]
            return ClassificationResult(
                vuk_sinif=vuk_class.sinif,
                beklenen_faydali_omur=vuk_class.faydali_omur_yil,
                guven_skoru=score,
                eslesme_turu='keyword',
                eslesen_keyword=best_mapping.keyword,
                aciklama_gerekcesi=(
                    f"'{best_mapping.keyword}' anahtar kelimesi aciklamada bulundu, "
                    f"{vuk_class.sinif} sinifina eslestirildi"
                )
            )

    # 2. Fallback to fuzzy matching
    fuzzy_matches = []
    for mapping in mappings:
        # Token set ratio handles word order differences
        score = fuzz.token_set_ratio(mapping.keyword, desc_normalized)
        partial_score = fuzz.partial_ratio(mapping.keyword, desc_normalized)
        best_score = max(score, partial_score)

        if best_score >= MIN_FUZZY_SCORE:
            fuzzy_matches.append((mapping, best_score))

    # Sort by score * priority factor
    fuzzy_matches.sort(key=lambda x: x[1] * (1 + min(x[0].priority / 100, 0.1)), reverse=True)

    if fuzzy_matches:
        best_mapping, score = fuzzy_matches[0]

        # Check for ambiguity
        if len(fuzzy_matches) >= 2:
            second_mapping, second_score = fuzzy_matches[1]
            if (second_mapping.sinif.lower() != best_mapping.sinif.lower() and
                second_score >= score * 0.9):
                return ClassificationResult(
                    vuk_sinif=None,
                    beklenen_faydali_omur=None,
                    guven_skoru=score,
                    eslesme_turu='none',
                    eslesen_keyword=None,
                    aciklama_gerekcesi=(
                        f"Fuzzy eslesme belirsiz: '{best_mapping.keyword}' (%{score:.0f}) vs "
                        f"'{second_mapping.keyword}' (%{second_score:.0f})"
                    )
                )

        vuk_key = best_mapping.sinif.lower()
        if vuk_key in vuk_classes:
            vuk_class = vuk_classes[vuk_key]
            return ClassificationResult(
                vuk_sinif=vuk_class.sinif,
                beklenen_faydali_omur=vuk_class.faydali_omur_yil,
                guven_skoru=score,
                eslesme_turu='fuzzy',
                eslesen_keyword=best_mapping.keyword,
                aciklama_gerekcesi=(
                    f"'{best_mapping.keyword}' ile %{score:.0f} benzerlik, "
                    f"{vuk_class.sinif} sinifina eslestirildi"
                )
            )

    # No match found
    return ClassificationResult(
        vuk_sinif=None,
        beklenen_faydali_omur=None,
        guven_skoru=0.0,
        eslesme_turu='none',
        eslesen_keyword=None,
        aciklama_gerekcesi=f"Hicbir anahtar kelime ile eslestirilemedi"
    )


# =============================================================================
# AUDIT LOGIC
# =============================================================================
def audit_row(
    row: pd.Series,
    vuk_classes: Dict[str, VUKClass],
    mappings: List[KeywordMapping]
) -> Dict:
    """Audit a single row and return result dict."""

    aciklama = row['_aciklama']
    sure = row['_sure']
    satir_no = row['_satir_no']

    # Classify
    classification = classify_asset(aciklama, vuk_classes, mappings)

    # Determine result
    if classification.eslesme_turu == 'none' or classification.guven_skoru < CONFIDENCE_THRESHOLD:
        if classification.guven_skoru < CONFIDENCE_THRESHOLD and classification.guven_skoru > 0:
            sonuc = 'INCELE'
            denetim_notu = f"Dusuk guven skoru (%{classification.guven_skoru:.0f} < %{CONFIDENCE_THRESHOLD:.0f})"
        else:
            sonuc = 'INCELE'
            denetim_notu = classification.aciklama_gerekcesi
    elif pd.isna(sure):
        sonuc = 'INCELE'
        denetim_notu = "Süre degeri eksik"
    elif int(sure) == classification.beklenen_faydali_omur:
        sonuc = 'UYUMLU'
        denetim_notu = f"Faydali omur dogru: {int(sure)} yil"
    else:
        sonuc = 'HATALI'
        denetim_notu = (
            f"Faydali omur hatali: uygulanan={int(sure)} yil, "
            f"beklenen={classification.beklenen_faydali_omur} yil"
        )

    return {
        '_satir_no': satir_no,
        'vuk_sinif': classification.vuk_sinif,
        'beklenen_faydali_omur': classification.beklenen_faydali_omur,
        'guven_skoru': classification.guven_skoru,
        'eslesme_turu': classification.eslesme_turu,
        'eslesen_keyword': classification.eslesen_keyword,
        'aciklama_gerekcesi': classification.aciklama_gerekcesi,
        'sonuc': sonuc,
        'denetim_notu': denetim_notu,
    }


# =============================================================================
# OUTPUT GENERATION
# =============================================================================
def export_report(
    df_results: pd.DataFrame,
    output_path: Path
) -> None:
    """Export results to Excel with HATALI, UYUMLU, INCELE sheets."""

    wb = Workbook()

    # Styles
    header_font = Font(bold=True, color='FFFFFF')
    header_fill_hatali = PatternFill(start_color='FF4444', end_color='FF4444', fill_type='solid')
    header_fill_uyumlu = PatternFill(start_color='44AA44', end_color='44AA44', fill_type='solid')
    header_fill_incele = PatternFill(start_color='FFAA44', end_color='FFAA44', fill_type='solid')
    thin_border = Border(
        left=Side(style='thin'), right=Side(style='thin'),
        top=Side(style='thin'), bottom=Side(style='thin')
    )

    def write_sheet(ws, df, header_fill):
        # Remove internal columns for display
        display_cols = [c for c in df.columns if not c.startswith('_')]
        df_display = df[display_cols].copy()

        for r_idx, row in enumerate(dataframe_to_rows(df_display, index=False, header=True), 1):
            for c_idx, value in enumerate(row, 1):
                cell = ws.cell(row=r_idx, column=c_idx, value=value)
                cell.border = thin_border
                if r_idx == 1:
                    cell.font = header_font
                    cell.fill = header_fill
                    cell.alignment = Alignment(horizontal='center', wrap_text=True)

        # Auto-width
        for col in ws.columns:
            max_len = max(len(str(cell.value or '')) for cell in col)
            ws.column_dimensions[col[0].column_letter].width = min(max_len + 2, 50)

        ws.freeze_panes = 'A2'

    # HATALI sheet
    df_hatali = df_results[df_results['sonuc'] == 'HATALI'].copy()
    ws_hatali = wb.active
    ws_hatali.title = 'HATALI'
    write_sheet(ws_hatali, df_hatali, header_fill_hatali)

    # UYUMLU sheet
    df_uyumlu = df_results[df_results['sonuc'] == 'UYUMLU'].copy()
    ws_uyumlu = wb.create_sheet('UYUMLU')
    write_sheet(ws_uyumlu, df_uyumlu, header_fill_uyumlu)

    # INCELE sheet
    df_incele = df_results[df_results['sonuc'] == 'INCELE'].copy()
    ws_incele = wb.create_sheet('INCELE')
    write_sheet(ws_incele, df_incele, header_fill_incele)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(output_path)


# =============================================================================
# MAIN
# =============================================================================
def main():
    parser = argparse.ArgumentParser(
        description='Turkish VUK Useful Life Audit Tool - Faydali Omur Kontrol Araci'
    )
    parser.add_argument(
        '--in', dest='input_file', required=True,
        help='Giris Excel dosyasi (.xls veya .xlsx)'
    )
    parser.add_argument(
        '--out', dest='output_file', default='output/report_out.xlsx',
        help='Cikti raporu (varsayilan: output/report_out.xlsx)'
    )
    parser.add_argument(
        '--rules', dest='rules_file', default=None,
        help='Kurallar dosyasi (varsayilan: rules_amortisman.xlsx)'
    )

    args = parser.parse_args()

    tool_root = Path(__file__).parent
    input_path = Path(args.input_file)
    output_path = Path(args.output_file)

    if args.rules_file:
        rules_path = Path(args.rules_file)
    else:
        rules_path = tool_root / 'rules_amortisman.xlsx'

    print("""
╔════════════════════════════════════════════════════════════╗
║    FAYDALI OMUR KONTROL ARACI                              ║
║    Turkish VUK Useful Life Audit Tool                      ║
╚════════════════════════════════════════════════════════════╝
    """)

    print(f"Giris: {input_path}")
    print(f"Kurallar: {rules_path}")
    print(f"Cikti: {output_path}")

    # Validate files
    if not input_path.exists():
        print(f"\n[HATA] Giris dosyasi bulunamadi: {input_path}")
        sys.exit(1)

    if not rules_path.exists():
        print(f"\n[HATA] Kurallar dosyasi bulunamadi: {rules_path}")
        print(f"       Lutfen 'python create_rules.py' ile olusturun.")
        sys.exit(1)

    # Load rules
    print("\n[1/4] Kurallar yukleniyor...")
    try:
        vuk_classes, mappings = load_rules(rules_path)
        print(f"      VUK siniflari: {len(vuk_classes)}")
        print(f"      Anahtar kelimeler: {len(mappings)}")
    except Exception as e:
        print(f"[HATA] Kurallar yuklenemedi: {e}")
        sys.exit(1)

    # Load input
    print("\n[2/4] Giris dosyasi okunuyor...")
    try:
        df, sheet_name, header_row = load_input_data(input_path)
        print(f"      Sayfa: {sheet_name}")
        print(f"      Baslik satiri: {header_row + 1}")
        print(f"      Varlik sayisi: {len(df)}")
    except Exception as e:
        print(f"[HATA] Dosya okunamadi: {e}")
        sys.exit(1)

    # Audit
    print("\n[3/4] Denetim yapiliyor...")
    results = []
    for _, row in df.iterrows():
        result = audit_row(row, vuk_classes, mappings)
        results.append(result)

    # Merge results with original data
    df_audit = pd.DataFrame(results)
    df_results = df.join(df_audit.drop(columns=['_satir_no']))

    # Count
    hatali = (df_results['sonuc'] == 'HATALI').sum()
    uyumlu = (df_results['sonuc'] == 'UYUMLU').sum()
    incele = (df_results['sonuc'] == 'INCELE').sum()

    print(f"      HATALI: {hatali}")
    print(f"      UYUMLU: {uyumlu}")
    print(f"      INCELE: {incele}")

    # Export
    print("\n[4/4] Rapor olusturuluyor...")
    try:
        export_report(df_results, output_path)
        print(f"      Kaydedildi: {output_path}")
    except Exception as e:
        print(f"[HATA] Rapor olusturulamadi: {e}")
        sys.exit(1)

    # Summary
    print(f"""
════════════════════════════════════════════════════════════
SONUC OZETI
════════════════════════════════════════════════════════════
Toplam: {len(df)}
  HATALI: {hatali} ({hatali/len(df)*100:.1f}%)
  UYUMLU: {uyumlu} ({uyumlu/len(df)*100:.1f}%)
  INCELE: {incele} ({incele/len(df)*100:.1f}%)
════════════════════════════════════════════════════════════
    """)

    if hatali > 0:
        print("[!] HATALI varliklar tespit edildi - raporu inceleyin.")
    elif incele > 0:
        print("[!] INCELE gerektiren varliklar var - manuel kontrol edin.")
    else:
        print("[OK] Tum varliklar VUK'a uyumlu.")


if __name__ == '__main__':
    main()
