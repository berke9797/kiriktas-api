#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Turkish VUK Amortization Audit Tool
===================================

Production-grade tool for auditing fixed asset (ATİK/demirbaş) amortization
against Turkish Tax Procedure Law (Vergi Usul Kanunu - VUK) rules.

Usage:
    python run_audit.py <company_assets.xlsx> [--rules <rules.xlsx>] [--output <output.xlsx>]

Example:
    python run_audit.py sirket_varliklari.xlsx
    python run_audit.py assets.xlsx --rules my_rules.xlsx --output rapor.xlsx

The tool will:
1. Normalize the input Excel file (auto-detect header, map columns)
2. Classify each asset using fuzzy matching against VUK rules
3. Compare applied rates/useful life against expected values
4. Generate report with HATALI/UYUMLU/İNCELE classification
"""

import argparse
import sys
from pathlib import Path
from datetime import datetime

# Add src to path for imports
sys.path.insert(0, str(Path(__file__).parent))

from src.normalizer import (
    normalize_excel,
    print_normalization_summary,
    NormalizationError,
    MissingColumnError,
    HeaderNotFoundError,
)
from src.classifier import AssetClassifier, ClassificationError
from src.auditor import AmortizationAuditor, print_audit_summary
from src.config import DEFAULT_RULES_FILE, DEFAULT_OUTPUT_DIR, DEFAULT_OUTPUT_FILE


def get_tool_root() -> Path:
    """Get the root directory of this tool."""
    return Path(__file__).parent.resolve()


def main():
    """Main entry point."""
    parser = argparse.ArgumentParser(
        description='Turkish VUK Amortization Audit Tool - Amortisman Denetim Araci',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Ornekler:
  python run_audit.py sirket_varliklari.xlsx
  python run_audit.py assets.xlsx --rules ozel_kurallar.xlsx
  python run_audit.py assets.xlsx --output denetim_raporu.xlsx

Cikti raporu uc sayfa icerir:
  - HATALI: VUK kurallarina uyumsuz varliklar
  - UYUMLU: VUK kurallarina uygun varliklar
  - INCELE: Dusuk guven skoru veya eksik veri nedeniyle manuel inceleme gerekli
        """
    )

    parser.add_argument(
        'input_file',
        type=str,
        help='Sirket varlik listesi Excel dosyasi (company_assets.xlsx)'
    )

    parser.add_argument(
        '--rules', '-r',
        type=str,
        default=None,
        help=f'VUK kurallar dosyasi (varsayilan: {DEFAULT_RULES_FILE})'
    )

    parser.add_argument(
        '--output', '-o',
        type=str,
        default=None,
        help=f'Cikti raporu dosya yolu (varsayilan: {DEFAULT_OUTPUT_DIR}/{DEFAULT_OUTPUT_FILE})'
    )

    parser.add_argument(
        '--sheet', '-s',
        type=str,
        default=None,
        help='Okunacak Excel sayfasi adi (varsayilan: ilk sayfa)'
    )

    parser.add_argument(
        '--verbose', '-v',
        action='store_true',
        help='Detayli cikti goster'
    )

    args = parser.parse_args()

    # Resolve paths
    tool_root = get_tool_root()
    input_path = Path(args.input_file)

    if args.rules:
        rules_path = Path(args.rules)
    else:
        rules_path = tool_root / DEFAULT_RULES_FILE

    if args.output:
        output_path = Path(args.output)
    else:
        # Generate timestamped output filename
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        output_dir = tool_root / DEFAULT_OUTPUT_DIR
        output_path = output_dir / f"report_{timestamp}.xlsx"

    # Print banner
    print("""
╔══════════════════════════════════════════════════════════════╗
║     TURK VUK AMORTISMAN DENETIM ARACI                        ║
║     Turkish VUK Amortization Audit Tool v1.0                 ║
╚══════════════════════════════════════════════════════════════╝
    """)

    print(f"Giris dosyasi: {input_path}")
    print(f"Kurallar dosyasi: {rules_path}")
    print(f"Cikti dosyasi: {output_path}")

    # Validate input file exists
    if not input_path.exists():
        print(f"\n[HATA] Giris dosyasi bulunamadi: {input_path}")
        sys.exit(1)

    # Validate rules file exists
    if not rules_path.exists():
        print(f"\n[HATA] Kurallar dosyasi bulunamadi: {rules_path}")
        print(f"       Lutfen rules_amortisman.xlsx dosyasini olusturun veya --rules ile belirtin.")
        sys.exit(1)

    # Step 1: Normalize input file
    print(f"\n[1/4] Excel dosyasi normalize ediliyor...")
    try:
        norm_result = normalize_excel(input_path, args.sheet)
        if args.verbose:
            print_normalization_summary(norm_result)
        else:
            print(f"      Baslik satiri: {norm_result.header_row + 1}")
            print(f"      Bulunan varlik sayisi: {len(norm_result.df)}")
            if norm_result.warnings:
                for w in norm_result.warnings:
                    print(f"      [UYARI] {w}")
    except HeaderNotFoundError as e:
        print(f"\n[HATA] Baslik satiri bulunamadi:")
        print(f"       {e}")
        print(f"\n       Lutfen Excel dosyasinin gerekli sutunlari icerdiginden emin olun.")
        sys.exit(1)
    except MissingColumnError as e:
        print(f"\n[HATA] Zorunlu sutunlar eksik:")
        print(f"       {e}")
        sys.exit(1)
    except NormalizationError as e:
        print(f"\n[HATA] Dosya normalize edilemedi:")
        print(f"       {e}")
        sys.exit(1)

    # Step 2: Load classification rules
    print(f"\n[2/4] VUK kurallari yukleniyor...")
    try:
        classifier = AssetClassifier(rules_path)
        if args.verbose:
            print(f"      {classifier.get_rules_summary()}")
        else:
            print(f"      VUK siniflari: {len(classifier.vuk_classes)}")
            print(f"      Anahtar kelimeler: {len(classifier.keyword_mappings)}")
    except ClassificationError as e:
        print(f"\n[HATA] Kurallar yuklenemedi:")
        print(f"       {e}")
        sys.exit(1)

    # Step 3: Run audit
    print(f"\n[3/4] Denetim yapiliyor...")
    auditor = AmortizationAuditor(classifier)
    auditor.audit_dataframe(norm_result.df)

    summary = auditor.get_summary()
    print(f"      Toplam: {summary['toplam']}")
    print(f"      Hatali: {summary['hatali']}")
    print(f"      Uyumlu: {summary['uyumlu']}")
    print(f"      Incelenmeli: {summary['incele']}")

    # Step 4: Export results
    print(f"\n[4/4] Rapor olusturuluyor...")
    try:
        output_file = auditor.export_to_excel(output_path)
        print(f"      Rapor kaydedildi: {output_file}")
    except Exception as e:
        print(f"\n[HATA] Rapor olusturulamadi:")
        print(f"       {e}")
        sys.exit(1)

    # Print summary
    print_audit_summary(auditor)

    # Return appropriate exit code
    if summary['hatali'] > 0:
        print("[SONUC] Denetim tamamlandi - HATALI varliklar tespit edildi.")
        sys.exit(0)  # Still success, just with findings
    elif summary['incele'] > 0:
        print("[SONUC] Denetim tamamlandi - Manuel inceleme gereken varliklar var.")
        sys.exit(0)
    else:
        print("[SONUC] Denetim tamamlandi - Tum varliklar VUK'a uyumlu.")
        sys.exit(0)


if __name__ == '__main__':
    main()
