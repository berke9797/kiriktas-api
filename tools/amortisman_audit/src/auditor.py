# -*- coding: utf-8 -*-
"""
Audit Engine for Turkish VUK Amortization Audit Tool.

Compares applied useful life and depreciation rates against VUK rules:
- HATALI: Applied values don't match VUK rules
- UYUMLU: Applied values match VUK rules
- İNCELE: Needs manual review (low confidence or missing data)

Each row includes full audit trail explaining the classification.
"""

from pathlib import Path
from typing import Dict, List, Tuple, Optional
from dataclasses import dataclass
from enum import Enum

import pandas as pd
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils.dataframe import dataframe_to_rows

from .config import (
    CONFIDENCE_THRESHOLD,
    RATE_TOLERANCE,
    LIFE_TOLERANCE,
    OUTPUT_COLUMNS,
    OUTPUT_SHEET_HATALI,
    OUTPUT_SHEET_UYUMLU,
    OUTPUT_SHEET_INCELE,
)
from .classifier import AssetClassifier, ClassificationResult


class AuditResult(Enum):
    """Possible audit results."""
    HATALI = "HATALI"   # Incorrect/non-compliant
    UYUMLU = "UYUMLU"   # Compliant
    INCELE = "INCELE"   # Needs manual review


@dataclass
class AuditRowResult:
    """Complete audit result for a single row."""
    satir_no: int
    aciklama: str
    alis_tarihi: Optional[str]
    maliyet: Optional[float]
    kullanilan_faydali_omur: Optional[int]
    kullanilan_oran: Optional[float]
    eslesen_sinif: Optional[str]
    beklenen_faydali_omur: Optional[int]
    beklenen_oran: Optional[float]
    esleme_guven_skoru: float
    esleme_aciklamasi: str
    omur_uyumu: str
    oran_uyumu: str
    sonuc: AuditResult
    denetim_notu: str


class AmortizationAuditor:
    """
    Audits amortization rates and useful life against VUK rules.

    Workflow:
    1. Classify each asset using the classifier
    2. Compare applied vs expected values
    3. Determine result (HATALI/UYUMLU/İNCELE)
    4. Generate output report with full audit trail
    """

    def __init__(self, classifier: AssetClassifier):
        """
        Initialize auditor with a classifier.

        Args:
            classifier: Configured AssetClassifier instance
        """
        self.classifier = classifier
        self.results: List[AuditRowResult] = []

    def _compare_values(
        self,
        applied_life: Optional[int],
        expected_life: Optional[int],
        applied_rate: Optional[float],
        expected_rate: Optional[float]
    ) -> Tuple[str, str, List[str]]:
        """
        Compare applied vs expected values.

        Returns:
            Tuple of (life_match, rate_match, notes)
            where match values are "Evet", "Hayir", or "Belirsiz"
        """
        notes = []

        # Compare useful life
        if applied_life is None:
            life_match = "Belirsiz"
            notes.append("Uygulanan faydali omur bilgisi eksik")
        elif expected_life is None:
            life_match = "Belirsiz"
            notes.append("Beklenen faydali omur bilinmiyor")
        elif abs(applied_life - expected_life) <= LIFE_TOLERANCE:
            life_match = "Evet"
        else:
            life_match = "Hayir"
            notes.append(
                f"Faydali omur uyumsuz: "
                f"uygulanan={applied_life} yil, beklenen={expected_life} yil"
            )

        # Compare rate
        if applied_rate is None:
            rate_match = "Belirsiz"
            notes.append("Uygulanan amortisman orani bilgisi eksik")
        elif expected_rate is None:
            rate_match = "Belirsiz"
            notes.append("Beklenen amortisman orani bilinmiyor")
        elif abs(applied_rate - expected_rate) <= RATE_TOLERANCE:
            rate_match = "Evet"
        else:
            rate_match = "Hayir"
            notes.append(
                f"Amortisman orani uyumsuz: "
                f"uygulanan=%{applied_rate:.2f}, beklenen=%{expected_rate:.2f}"
            )

        return life_match, rate_match, notes

    def _determine_result(
        self,
        classification: ClassificationResult,
        life_match: str,
        rate_match: str
    ) -> Tuple[AuditResult, str]:
        """
        Determine final audit result and explanation.

        Args:
            classification: Classification result
            life_match: Life comparison result
            rate_match: Rate comparison result

        Returns:
            Tuple of (AuditResult, explanation_note)
        """
        # If classification needs review or confidence is low
        if classification.needs_review:
            if classification.confidence_score < CONFIDENCE_THRESHOLD:
                return (
                    AuditResult.INCELE,
                    f"Dusuk guven skoru (%{classification.confidence_score:.0f} < "
                    f"%{CONFIDENCE_THRESHOLD:.0f}) - manuel inceleme gerekli"
                )
            else:
                return (
                    AuditResult.INCELE,
                    f"Siniflandirma belirsiz: {classification.explanation}"
                )

        # If we couldn't classify at all
        if classification.asset_class is None:
            return (
                AuditResult.INCELE,
                "Varlik siniflandirilamadi - manuel inceleme gerekli"
            )

        # If any comparison is "Belirsiz" (missing data)
        if life_match == "Belirsiz" or rate_match == "Belirsiz":
            return (
                AuditResult.INCELE,
                "Eksik veri nedeniyle karsilastirma yapilamadi"
            )

        # Check for mismatches
        if life_match == "Hayir" or rate_match == "Hayir":
            issues = []
            if life_match == "Hayir":
                issues.append("faydali omur")
            if rate_match == "Hayir":
                issues.append("amortisman orani")
            return (
                AuditResult.HATALI,
                f"VUK kurallarina uyumsuz: {' ve '.join(issues)}"
            )

        # All checks passed
        return (
            AuditResult.UYUMLU,
            f"VUK kurallarina uyumlu ({classification.asset_class})"
        )

    def audit_row(
        self,
        row: pd.Series
    ) -> AuditRowResult:
        """
        Audit a single row.

        Args:
            row: DataFrame row with standardized columns

        Returns:
            AuditRowResult with complete audit trail
        """
        # Extract values
        satir_no = int(row.get('satir_no', 0))
        aciklama = str(row.get('aciklama', ''))
        alis_tarihi = row.get('alis_tarihi')
        maliyet = row.get('maliyet')
        kullanilan_faydali_omur = row.get('kullanilan_faydali_omur')
        kullanilan_oran = row.get('kullanilan_oran')

        # Format date for output
        if pd.notna(alis_tarihi):
            try:
                alis_tarihi_str = pd.to_datetime(alis_tarihi).strftime('%Y-%m-%d')
            except:
                alis_tarihi_str = str(alis_tarihi)
        else:
            alis_tarihi_str = None

        # Handle NaN values
        if pd.isna(kullanilan_faydali_omur):
            kullanilan_faydali_omur = None
        else:
            kullanilan_faydali_omur = int(kullanilan_faydali_omur)

        if pd.isna(kullanilan_oran):
            kullanilan_oran = None

        if pd.isna(maliyet):
            maliyet = None

        # Classify the asset
        classification = self.classifier.classify(aciklama)

        # Compare values
        life_match, rate_match, comparison_notes = self._compare_values(
            applied_life=kullanilan_faydali_omur,
            expected_life=classification.useful_life_years,
            applied_rate=kullanilan_oran,
            expected_rate=classification.normal_rate
        )

        # Determine result
        result, audit_note = self._determine_result(
            classification, life_match, rate_match
        )

        # Add comparison notes to audit note if relevant
        if comparison_notes and result == AuditResult.HATALI:
            audit_note = f"{audit_note}. " + "; ".join(comparison_notes)

        return AuditRowResult(
            satir_no=satir_no,
            aciklama=aciklama,
            alis_tarihi=alis_tarihi_str,
            maliyet=maliyet,
            kullanilan_faydali_omur=kullanilan_faydali_omur,
            kullanilan_oran=kullanilan_oran,
            eslesen_sinif=classification.asset_class,
            beklenen_faydali_omur=classification.useful_life_years,
            beklenen_oran=classification.normal_rate,
            esleme_guven_skoru=classification.confidence_score,
            esleme_aciklamasi=classification.explanation,
            omur_uyumu=life_match,
            oran_uyumu=rate_match,
            sonuc=result,
            denetim_notu=audit_note
        )

    def audit_dataframe(self, df: pd.DataFrame) -> None:
        """
        Audit all rows in a DataFrame.

        Args:
            df: Normalized DataFrame with asset data
        """
        self.results = []

        for _, row in df.iterrows():
            result = self.audit_row(row)
            self.results.append(result)

    def get_summary(self) -> Dict[str, int]:
        """Get summary statistics of audit results."""
        summary = {
            'toplam': len(self.results),
            'hatali': sum(1 for r in self.results if r.sonuc == AuditResult.HATALI),
            'uyumlu': sum(1 for r in self.results if r.sonuc == AuditResult.UYUMLU),
            'incele': sum(1 for r in self.results if r.sonuc == AuditResult.INCELE),
        }
        return summary

    def _results_to_dataframe(
        self,
        filter_result: Optional[AuditResult] = None
    ) -> pd.DataFrame:
        """Convert results to DataFrame, optionally filtering by result type."""
        if filter_result:
            filtered = [r for r in self.results if r.sonuc == filter_result]
        else:
            filtered = self.results

        if not filtered:
            return pd.DataFrame(columns=OUTPUT_COLUMNS)

        data = []
        for r in filtered:
            data.append({
                'satir_no': r.satir_no,
                'aciklama': r.aciklama,
                'alis_tarihi': r.alis_tarihi,
                'maliyet': r.maliyet,
                'kullanilan_faydali_omur': r.kullanilan_faydali_omur,
                'kullanilan_oran': r.kullanilan_oran,
                'eslesen_sinif': r.eslesen_sinif,
                'beklenen_faydali_omur': r.beklenen_faydali_omur,
                'beklenen_oran': r.beklenen_oran,
                'esleme_guven_skoru': r.esleme_guven_skoru,
                'esleme_aciklamasi': r.esleme_aciklamasi,
                'omur_uyumu': r.omur_uyumu,
                'oran_uyumu': r.oran_uyumu,
                'sonuc': r.sonuc.value,
                'denetim_notu': r.denetim_notu,
            })

        return pd.DataFrame(data)

    def export_to_excel(self, output_path: str | Path) -> Path:
        """
        Export audit results to Excel with three sheets.

        Args:
            output_path: Path for output Excel file

        Returns:
            Path to created file
        """
        output_path = Path(output_path)
        output_path.parent.mkdir(parents=True, exist_ok=True)

        wb = Workbook()

        # Define styles
        header_font = Font(bold=True, color='FFFFFF')
        header_fill_hatali = PatternFill(start_color='FF4444', end_color='FF4444', fill_type='solid')
        header_fill_uyumlu = PatternFill(start_color='44AA44', end_color='44AA44', fill_type='solid')
        header_fill_incele = PatternFill(start_color='FFAA44', end_color='FFAA44', fill_type='solid')
        header_alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
        thin_border = Border(
            left=Side(style='thin'),
            right=Side(style='thin'),
            top=Side(style='thin'),
            bottom=Side(style='thin')
        )

        def style_sheet(ws, header_fill):
            """Apply styling to a worksheet."""
            # Style header row
            for cell in ws[1]:
                cell.font = header_font
                cell.fill = header_fill
                cell.alignment = header_alignment
                cell.border = thin_border

            # Style data cells and auto-width columns
            for col in ws.columns:
                max_length = 0
                column = col[0].column_letter
                for cell in col:
                    cell.border = thin_border
                    cell.alignment = Alignment(vertical='center', wrap_text=True)
                    try:
                        if cell.value:
                            max_length = max(max_length, len(str(cell.value)))
                    except:
                        pass
                adjusted_width = min(max_length + 2, 50)
                ws.column_dimensions[column].width = adjusted_width

            # Freeze header row
            ws.freeze_panes = 'A2'

        # Create HATALI sheet
        df_hatali = self._results_to_dataframe(AuditResult.HATALI)
        ws_hatali = wb.active
        ws_hatali.title = OUTPUT_SHEET_HATALI
        for r_idx, row in enumerate(dataframe_to_rows(df_hatali, index=False, header=True), 1):
            for c_idx, value in enumerate(row, 1):
                ws_hatali.cell(row=r_idx, column=c_idx, value=value)
        style_sheet(ws_hatali, header_fill_hatali)

        # Create UYUMLU sheet
        df_uyumlu = self._results_to_dataframe(AuditResult.UYUMLU)
        ws_uyumlu = wb.create_sheet(OUTPUT_SHEET_UYUMLU)
        for r_idx, row in enumerate(dataframe_to_rows(df_uyumlu, index=False, header=True), 1):
            for c_idx, value in enumerate(row, 1):
                ws_uyumlu.cell(row=r_idx, column=c_idx, value=value)
        style_sheet(ws_uyumlu, header_fill_uyumlu)

        # Create INCELE sheet
        df_incele = self._results_to_dataframe(AuditResult.INCELE)
        ws_incele = wb.create_sheet(OUTPUT_SHEET_INCELE)
        for r_idx, row in enumerate(dataframe_to_rows(df_incele, index=False, header=True), 1):
            for c_idx, value in enumerate(row, 1):
                ws_incele.cell(row=r_idx, column=c_idx, value=value)
        style_sheet(ws_incele, header_fill_incele)

        wb.save(output_path)
        return output_path


def print_audit_summary(auditor: AmortizationAuditor) -> None:
    """Print a summary of audit results."""
    summary = auditor.get_summary()

    print(f"\n{'='*60}")
    print("DENETIM SONUCU OZETI")
    print(f"{'='*60}")
    print(f"Toplam varlik sayisi: {summary['toplam']}")
    print(f"\n  HATALI (VUK'a uyumsuz):     {summary['hatali']:4d}")
    print(f"  UYUMLU (VUK'a uygun):       {summary['uyumlu']:4d}")
    print(f"  INCELE (Manuel inceleme):   {summary['incele']:4d}")

    if summary['toplam'] > 0:
        hatali_pct = summary['hatali'] / summary['toplam'] * 100
        uyumlu_pct = summary['uyumlu'] / summary['toplam'] * 100
        incele_pct = summary['incele'] / summary['toplam'] * 100

        print(f"\n  Uyum orani: %{uyumlu_pct:.1f}")
        print(f"  Hata orani: %{hatali_pct:.1f}")
        print(f"  Inceleme orani: %{incele_pct:.1f}")

    print(f"{'='*60}\n")
