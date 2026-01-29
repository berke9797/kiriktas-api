# -*- coding: utf-8 -*-
"""
Excel Normalization Layer for Turkish VUK Amortization Audit Tool.

Handles arbitrary Excel formats from clients:
- Auto-detects header row
- Maps columns using configurable synonym dictionary
- Fails loudly with clear error messages if columns are missing
- Outputs standardized DataFrame with Turkish column names
"""

import re
from pathlib import Path
from typing import Dict, List, Optional, Tuple, Any
from dataclasses import dataclass

import pandas as pd
from openpyxl import load_workbook

from .config import (
    COLUMN_SYNONYMS,
    REQUIRED_COLUMNS,
    STANDARD_COLUMNS,
    MAX_HEADER_SCAN_ROWS,
    MIN_HEADER_COLUMNS_MATCH,
)


class NormalizationError(Exception):
    """Raised when normalization fails due to missing or invalid data."""
    pass


class MissingColumnError(NormalizationError):
    """Raised when a required column cannot be found."""
    pass


class HeaderNotFoundError(NormalizationError):
    """Raised when header row cannot be detected."""
    pass


@dataclass
class NormalizationResult:
    """Result of normalization process."""
    df: pd.DataFrame
    header_row: int
    column_mapping: Dict[str, str]
    warnings: List[str]


def normalize_column_name(name: Any) -> str:
    """
    Normalize a column name for matching.

    - Converts to lowercase
    - Removes extra whitespace
    - Replaces spaces with underscores
    - Removes special characters except underscores
    - Handles Turkish characters
    """
    if name is None or pd.isna(name):
        return ""

    name = str(name).strip().lower()

    # Replace common separators with underscores
    name = re.sub(r'[\s\-\.]+', '_', name)

    # Remove special characters except underscores and Turkish letters
    name = re.sub(r'[^\w\u00e7\u011f\u0131\u00f6\u015f\u00fc\u00c7\u011e\u0130\u00d6\u015e\u00dc]', '', name)

    # Collapse multiple underscores
    name = re.sub(r'_+', '_', name)

    # Strip leading/trailing underscores
    name = name.strip('_')

    return name


def build_synonym_lookup() -> Dict[str, str]:
    """
    Build a reverse lookup dictionary from synonyms to standard names.

    Returns:
        Dict mapping normalized synonym -> standard column name
    """
    lookup = {}
    for standard_name, synonyms in COLUMN_SYNONYMS.items():
        for syn in synonyms:
            normalized = normalize_column_name(syn)
            if normalized:
                lookup[normalized] = standard_name
    return lookup


def find_column_match(
    column_name: str,
    synonym_lookup: Dict[str, str]
) -> Optional[str]:
    """
    Find the standard column name for a given column.

    Args:
        column_name: Raw column name from Excel
        synonym_lookup: Pre-built synonym lookup dictionary

    Returns:
        Standard column name if match found, None otherwise
    """
    normalized = normalize_column_name(column_name)
    if not normalized:
        return None

    # Direct lookup
    if normalized in synonym_lookup:
        return synonym_lookup[normalized]

    # Try partial matches (column contains synonym or synonym contains column)
    for syn, standard in synonym_lookup.items():
        # Check if the normalized column contains the synonym
        if len(syn) >= 3 and syn in normalized:
            return standard
        # Check if synonym contains the column (for very short columns)
        if len(normalized) >= 3 and normalized in syn:
            return standard

    return None


def detect_header_row(
    file_path: Path,
    sheet_name: Optional[str] = None
) -> Tuple[int, Dict[str, str], List[str]]:
    """
    Auto-detect the header row in an Excel file.

    Scans the first MAX_HEADER_SCAN_ROWS rows looking for a row that
    contains at least MIN_HEADER_COLUMNS_MATCH known column synonyms.

    Args:
        file_path: Path to Excel file
        sheet_name: Optional sheet name (uses first sheet if None)

    Returns:
        Tuple of (header_row_index, column_mapping, found_columns)

    Raises:
        HeaderNotFoundError: If no valid header row is found
    """
    # Load workbook to scan rows
    wb = load_workbook(file_path, read_only=True, data_only=True)

    if sheet_name:
        if sheet_name not in wb.sheetnames:
            raise NormalizationError(
                f"Sayfa bulunamadi: '{sheet_name}'. "
                f"Mevcut sayfalar: {wb.sheetnames}"
            )
        ws = wb[sheet_name]
    else:
        ws = wb.active

    synonym_lookup = build_synonym_lookup()
    best_match = None
    best_match_count = 0

    for row_idx, row in enumerate(ws.iter_rows(max_row=MAX_HEADER_SCAN_ROWS, values_only=True)):
        if row_idx >= MAX_HEADER_SCAN_ROWS:
            break

        # Skip completely empty rows
        if all(cell is None or str(cell).strip() == '' for cell in row):
            continue

        # Try to match columns in this row
        column_mapping = {}
        found_standards = set()

        for col_idx, cell_value in enumerate(row):
            if cell_value is None:
                continue

            standard_name = find_column_match(str(cell_value), synonym_lookup)
            if standard_name and standard_name not in found_standards:
                column_mapping[col_idx] = standard_name
                found_standards.add(standard_name)

        # Check if this row has enough required columns
        matched_required = [c for c in found_standards if c in REQUIRED_COLUMNS]
        match_count = len(matched_required)

        if match_count > best_match_count:
            best_match_count = match_count
            best_match = (row_idx, column_mapping, list(found_standards))

    wb.close()

    if best_match is None or best_match_count < MIN_HEADER_COLUMNS_MATCH:
        raise HeaderNotFoundError(
            f"Baslik satiri bulunamadi. Ilk {MAX_HEADER_SCAN_ROWS} satirda "
            f"en az {MIN_HEADER_COLUMNS_MATCH} gerekli sutun eslesmesi bekleniyor.\n"
            f"Gerekli sutunlar: {REQUIRED_COLUMNS}\n"
            f"Bulunan en iyi eslesme: {best_match_count} sutun"
        )

    return best_match


def validate_required_columns(
    column_mapping: Dict[int, str],
    found_columns: List[str]
) -> None:
    """
    Validate that all required columns are present.

    Args:
        column_mapping: Mapping of column index to standard name
        found_columns: List of found standard column names

    Raises:
        MissingColumnError: If any required column is missing
    """
    missing = [col for col in REQUIRED_COLUMNS if col not in found_columns]

    if missing:
        raise MissingColumnError(
            f"Zorunlu sutunlar bulunamadi: {missing}\n"
            f"Bulunan sutunlar: {found_columns}\n"
            f"Lutfen Excel dosyasinda asagidaki sutunlarin (veya esanlamlilarinin) "
            f"bulundugunu kontrol edin:\n"
            + "\n".join(
                f"  - {col}: {COLUMN_SYNONYMS[col][:5]}..."
                for col in missing
            )
        )


def convert_column_types(df: pd.DataFrame) -> Tuple[pd.DataFrame, List[str]]:
    """
    Convert columns to their expected types.

    Args:
        df: DataFrame with standardized column names

    Returns:
        Tuple of (converted DataFrame, list of warnings)
    """
    warnings = []
    df = df.copy()

    # Convert purchase date
    if 'alis_tarihi' in df.columns:
        original_count = df['alis_tarihi'].notna().sum()
        # Try to parse dates - handle multiple formats
        # First try standard parsing, then try dayfirst for Turkish format
        with pd.option_context('mode.chained_assignment', None):
            df['alis_tarihi'] = pd.to_datetime(
                df['alis_tarihi'],
                format='mixed',
                dayfirst=True,
                errors='coerce'
            )
        converted_count = df['alis_tarihi'].notna().sum()
        if converted_count < original_count:
            warnings.append(
                f"alis_tarihi: {original_count - converted_count} deger "
                f"tarihe donusturulemedi"
            )

    # Convert cost to float
    if 'maliyet' in df.columns:
        def parse_cost(val):
            if pd.isna(val):
                return None
            if isinstance(val, (int, float)):
                return float(val)
            # Handle Turkish number format (1.234,56 -> 1234.56)
            val_str = str(val).strip()
            # Remove thousand separators (dots in Turkish)
            val_str = val_str.replace('.', '')
            # Replace decimal comma with dot
            val_str = val_str.replace(',', '.')
            # Remove currency symbols and whitespace
            val_str = re.sub(r'[^\d.\-]', '', val_str)
            try:
                return float(val_str) if val_str else None
            except ValueError:
                return None

        original_count = df['maliyet'].notna().sum()
        df['maliyet'] = df['maliyet'].apply(parse_cost)
        converted_count = df['maliyet'].notna().sum()
        if converted_count < original_count:
            warnings.append(
                f"maliyet: {original_count - converted_count} deger "
                f"sayiya donusturulemedi"
            )

    # Convert useful life to int
    if 'kullanilan_faydali_omur' in df.columns:
        def parse_life(val):
            if pd.isna(val):
                return None
            if isinstance(val, (int, float)):
                return int(val) if not pd.isna(val) else None
            try:
                # Extract first number from string
                match = re.search(r'\d+', str(val))
                return int(match.group()) if match else None
            except (ValueError, AttributeError):
                return None

        original_count = df['kullanilan_faydali_omur'].notna().sum()
        df['kullanilan_faydali_omur'] = df['kullanilan_faydali_omur'].apply(parse_life)
        converted_count = df['kullanilan_faydali_omur'].notna().sum()
        if converted_count < original_count:
            warnings.append(
                f"kullanilan_faydali_omur: {original_count - converted_count} deger "
                f"tam sayiya donusturulemedi"
            )

    # Convert rate to float (handle percentage)
    if 'kullanilan_oran' in df.columns:
        def parse_rate(val):
            if pd.isna(val):
                return None
            if isinstance(val, (int, float)):
                rate = float(val)
                # If rate is > 1, assume it's already a percentage
                # If rate is <= 1, it might be decimal (0.20 = 20%)
                # We'll assume values <= 1 are decimal percentages
                if rate > 0 and rate <= 1:
                    rate = rate * 100
                return rate
            try:
                val_str = str(val).strip()
                # Remove % symbol
                val_str = val_str.replace('%', '')
                # Handle Turkish decimal
                val_str = val_str.replace(',', '.')
                rate = float(val_str)
                if rate > 0 and rate <= 1:
                    rate = rate * 100
                return rate
            except ValueError:
                return None

        original_count = df['kullanilan_oran'].notna().sum()
        df['kullanilan_oran'] = df['kullanilan_oran'].apply(parse_rate)
        converted_count = df['kullanilan_oran'].notna().sum()
        if converted_count < original_count:
            warnings.append(
                f"kullanilan_oran: {original_count - converted_count} deger "
                f"sayiya donusturulemedi"
            )

    # Ensure description is string
    if 'aciklama' in df.columns:
        df['aciklama'] = df['aciklama'].astype(str).str.strip()
        df.loc[df['aciklama'] == 'nan', 'aciklama'] = ''

    return df, warnings


def normalize_excel(
    file_path: str | Path,
    sheet_name: Optional[str] = None
) -> NormalizationResult:
    """
    Normalize an arbitrary Excel file to standard format.

    This is the main entry point for the normalization layer.

    Args:
        file_path: Path to the Excel file
        sheet_name: Optional sheet name (uses first sheet if None)

    Returns:
        NormalizationResult containing:
        - df: Standardized DataFrame
        - header_row: Index of detected header row
        - column_mapping: Mapping used
        - warnings: List of conversion warnings

    Raises:
        NormalizationError: If file cannot be normalized
        MissingColumnError: If required columns are missing
        HeaderNotFoundError: If header row cannot be detected
    """
    file_path = Path(file_path)

    if not file_path.exists():
        raise NormalizationError(f"Dosya bulunamadi: {file_path}")

    if not file_path.suffix.lower() in ['.xlsx', '.xls', '.xlsm']:
        raise NormalizationError(
            f"Desteklenmeyen dosya formati: {file_path.suffix}. "
            f"Sadece .xlsx, .xls, .xlsm desteklenir."
        )

    # Detect header row
    header_row, column_mapping, found_columns = detect_header_row(
        file_path, sheet_name
    )

    # Validate required columns are present
    validate_required_columns(column_mapping, found_columns)

    # Read the Excel file starting from header row
    df = pd.read_excel(
        file_path,
        sheet_name=sheet_name if sheet_name else 0,
        header=header_row,
        engine='openpyxl' if file_path.suffix.lower() == '.xlsx' else None
    )

    # Create mapping from original column names to standard names
    rename_mapping = {}
    for idx, standard_name in column_mapping.items():
        if idx < len(df.columns):
            original_name = df.columns[idx]
            rename_mapping[original_name] = standard_name

    # Rename columns
    df = df.rename(columns=rename_mapping)

    # Keep only standard columns
    df = df[[col for col in REQUIRED_COLUMNS if col in df.columns]]

    # Remove completely empty rows
    df = df.dropna(how='all')

    # Reset index
    df = df.reset_index(drop=True)

    # Add original row number (1-based, accounting for header)
    df.insert(0, 'satir_no', range(header_row + 2, header_row + 2 + len(df)))

    # Convert column types
    df, type_warnings = convert_column_types(df)

    # Filter out rows with empty descriptions
    empty_desc_count = (df['aciklama'] == '').sum()
    if empty_desc_count > 0:
        type_warnings.append(
            f"{empty_desc_count} satir bos aciklama nedeniyle atlanacak"
        )
        df = df[df['aciklama'] != '']

    return NormalizationResult(
        df=df,
        header_row=header_row,
        column_mapping=rename_mapping,  # original_name -> standard_name
        warnings=type_warnings
    )


def print_normalization_summary(result: NormalizationResult) -> None:
    """Print a summary of the normalization process."""
    print(f"\n{'='*60}")
    print("NORMALIZASYON OZETI")
    print(f"{'='*60}")
    print(f"Baslik satiri: {result.header_row + 1} (Excel satir numarasi)")
    print(f"Toplam satir: {len(result.df)}")
    print(f"\nSutun eslesmesi:")
    for orig, std in result.column_mapping.items():
        print(f"  {orig} -> {std}")

    if result.warnings:
        print(f"\nUyarilar:")
        for w in result.warnings:
            print(f"  ! {w}")

    print(f"{'='*60}\n")
