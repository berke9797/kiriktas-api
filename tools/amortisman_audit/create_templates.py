#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Creates template Excel files for the Amortization Audit Tool.

Run this script once to generate:
- templates/rules_amortisman.xlsx (VUK rules with VUK_LISTE and MAP sheets)
- templates/company_assets.xlsx (example company assets file)
"""

from pathlib import Path
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side


def create_rules_template(output_path: Path) -> None:
    """Create the VUK rules template with sample data."""
    wb = Workbook()

    # Define styles
    header_font = Font(bold=True, color='FFFFFF')
    header_fill = PatternFill(start_color='4472C4', end_color='4472C4', fill_type='solid')
    header_alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
    thin_border = Border(
        left=Side(style='thin'),
        right=Side(style='thin'),
        top=Side(style='thin'),
        bottom=Side(style='thin')
    )

    # =========================================================================
    # VUK_LISTE sheet - Asset classes with depreciation rules
    # =========================================================================
    ws_vuk = wb.active
    ws_vuk.title = 'VUK_LISTE'

    vuk_headers = ['asset_class', 'useful_life_years', 'normal_rate']
    vuk_data = [
        # Bilgisayar ve elektronik ekipman
        ('Bilgisayar', 4, 25.0),
        ('Dizustu Bilgisayar', 4, 25.0),
        ('Sunucu', 5, 20.0),
        ('Yazici', 5, 20.0),
        ('Fotokopi Makinesi', 5, 20.0),
        ('Projektor', 5, 20.0),
        ('Telefon Santrali', 10, 10.0),
        ('Kamera Sistemi', 5, 20.0),

        # Ofis mobilyasi
        ('Ofis Mobilyasi', 10, 10.0),
        ('Masa', 10, 10.0),
        ('Sandalye', 10, 10.0),
        ('Dolap', 10, 10.0),
        ('Koltuk', 10, 10.0),

        # Araclar
        ('Binek Otomobil', 5, 20.0),
        ('Ticari Arac', 5, 20.0),
        ('Kamyon', 5, 20.0),
        ('Motosiklet', 4, 25.0),
        ('Forklift', 10, 10.0),

        # Makine ve ekipman
        ('Uretim Makinesi', 10, 10.0),
        ('CNC Tezgahi', 10, 10.0),
        ('Kompressor', 10, 10.0),
        ('Jenerator', 10, 10.0),
        ('Klima', 10, 10.0),
        ('Asansor', 15, 6.67),

        # Bina ve yapılar
        ('Bina', 50, 2.0),
        ('Depo Binasi', 50, 2.0),
        ('Fabrika Binasi', 50, 2.0),

        # Yazilim ve gayrimaddi haklar
        ('Yazilim', 3, 33.33),
        ('Lisans', 5, 20.0),
        ('Patent', 10, 10.0),
        ('Marka', 15, 6.67),
    ]

    # Write headers
    for col_idx, header in enumerate(vuk_headers, 1):
        cell = ws_vuk.cell(row=1, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = header_alignment
        cell.border = thin_border

    # Write data
    for row_idx, row_data in enumerate(vuk_data, 2):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws_vuk.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    # Set column widths
    ws_vuk.column_dimensions['A'].width = 25
    ws_vuk.column_dimensions['B'].width = 20
    ws_vuk.column_dimensions['C'].width = 15

    # Freeze header
    ws_vuk.freeze_panes = 'A2'

    # =========================================================================
    # MAP sheet - Keyword to asset class mappings
    # =========================================================================
    ws_map = wb.create_sheet('MAP')

    map_headers = ['keyword', 'asset_class', 'priority']
    map_data = [
        # Bilgisayar ve elektronik
        ('laptop', 'Dizustu Bilgisayar', 100),
        ('dizustu', 'Dizustu Bilgisayar', 100),
        ('notebook', 'Dizustu Bilgisayar', 100),
        ('macbook', 'Dizustu Bilgisayar', 100),
        ('bilgisayar', 'Bilgisayar', 90),
        ('masaustu', 'Bilgisayar', 95),
        ('desktop', 'Bilgisayar', 95),
        ('pc', 'Bilgisayar', 80),
        ('imac', 'Bilgisayar', 95),
        ('server', 'Sunucu', 100),
        ('sunucu', 'Sunucu', 100),
        ('yazici', 'Yazici', 100),
        ('printer', 'Yazici', 100),
        ('fotokopi', 'Fotokopi Makinesi', 100),
        ('tarayici', 'Yazici', 80),
        ('scanner', 'Yazici', 80),
        ('projektor', 'Projektor', 100),
        ('projektör', 'Projektor', 100),
        ('projeksiyon', 'Projektor', 100),
        ('santral', 'Telefon Santrali', 100),
        ('pbx', 'Telefon Santrali', 100),
        ('kamera', 'Kamera Sistemi', 100),
        ('guvenlik kamerasi', 'Kamera Sistemi', 100),
        ('cctv', 'Kamera Sistemi', 100),
        ('monitor', 'Bilgisayar', 70),
        ('ekran', 'Bilgisayar', 60),

        # Ofis mobilyasi
        ('masa', 'Masa', 100),
        ('calisma masasi', 'Masa', 100),
        ('toplanti masasi', 'Masa', 100),
        ('sandalye', 'Sandalye', 100),
        ('koltuk', 'Koltuk', 100),
        ('ofis koltugu', 'Koltuk', 100),
        ('dolap', 'Dolap', 100),
        ('dosya dolabi', 'Dolap', 100),
        ('mobilya', 'Ofis Mobilyasi', 80),
        ('sehpa', 'Ofis Mobilyasi', 70),
        ('raf', 'Ofis Mobilyasi', 70),

        # Araclar
        ('otomobil', 'Binek Otomobil', 100),
        ('araba', 'Binek Otomobil', 90),
        ('arac', 'Binek Otomobil', 80),
        ('binek', 'Binek Otomobil', 100),
        ('sedan', 'Binek Otomobil', 90),
        ('suv', 'Binek Otomobil', 90),
        ('toyota', 'Binek Otomobil', 70),
        ('volkswagen', 'Binek Otomobil', 70),
        ('mercedes', 'Binek Otomobil', 70),
        ('bmw', 'Binek Otomobil', 70),
        ('audi', 'Binek Otomobil', 70),
        ('ford', 'Binek Otomobil', 70),
        ('renault', 'Binek Otomobil', 70),
        ('fiat', 'Binek Otomobil', 70),
        ('kamyonet', 'Ticari Arac', 100),
        ('minibus', 'Ticari Arac', 100),
        ('pickup', 'Ticari Arac', 100),
        ('kamyon', 'Kamyon', 100),
        ('tir', 'Kamyon', 100),
        ('motosiklet', 'Motosiklet', 100),
        ('motor', 'Motosiklet', 70),
        ('forklift', 'Forklift', 100),
        ('istif makinesi', 'Forklift', 100),
        ('transpalet', 'Forklift', 80),

        # Makine ve ekipman
        ('makine', 'Uretim Makinesi', 70),
        ('uretim', 'Uretim Makinesi', 60),
        ('cnc', 'CNC Tezgahi', 100),
        ('tezgah', 'CNC Tezgahi', 80),
        ('torna', 'CNC Tezgahi', 90),
        ('freze', 'CNC Tezgahi', 90),
        ('kompressor', 'Kompressor', 100),
        ('kompresör', 'Kompressor', 100),
        ('jenerator', 'Jenerator', 100),
        ('jeneratör', 'Jenerator', 100),
        ('guc kaynagi', 'Jenerator', 80),
        ('klima', 'Klima', 100),
        ('klimatizasyon', 'Klima', 100),
        ('hvac', 'Klima', 90),
        ('asansor', 'Asansor', 100),
        ('asansör', 'Asansor', 100),
        ('elevator', 'Asansor', 100),

        # Bina
        ('bina', 'Bina', 100),
        ('yapi', 'Bina', 80),
        ('insaat', 'Bina', 70),
        ('depo', 'Depo Binasi', 100),
        ('ambar', 'Depo Binasi', 90),
        ('fabrika', 'Fabrika Binasi', 100),
        ('uretim tesisi', 'Fabrika Binasi', 100),

        # Yazilim ve gayrimaddi
        ('yazilim', 'Yazilim', 100),
        ('software', 'Yazilim', 100),
        ('program', 'Yazilim', 80),
        ('erp', 'Yazilim', 90),
        ('sap', 'Yazilim', 90),
        ('microsoft', 'Yazilim', 70),
        ('office', 'Yazilim', 80),
        ('lisans', 'Lisans', 100),
        ('license', 'Lisans', 100),
        ('patent', 'Patent', 100),
        ('marka', 'Marka', 100),
        ('trademark', 'Marka', 100),
    ]

    # Write headers
    for col_idx, header in enumerate(map_headers, 1):
        cell = ws_map.cell(row=1, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = header_alignment
        cell.border = thin_border

    # Write data
    for row_idx, row_data in enumerate(map_data, 2):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws_map.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    # Set column widths
    ws_map.column_dimensions['A'].width = 25
    ws_map.column_dimensions['B'].width = 25
    ws_map.column_dimensions['C'].width = 12

    # Freeze header
    ws_map.freeze_panes = 'A2'

    # Save
    output_path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(output_path)
    print(f"Kurallar sablonu olusturuldu: {output_path}")


def create_assets_template(output_path: Path) -> None:
    """Create a sample company assets file with various formats."""
    wb = Workbook()

    # Define styles
    header_font = Font(bold=True, color='FFFFFF')
    header_fill = PatternFill(start_color='2E7D32', end_color='2E7D32', fill_type='solid')
    header_alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
    thin_border = Border(
        left=Side(style='thin'),
        right=Side(style='thin'),
        top=Side(style='thin'),
        bottom=Side(style='thin')
    )

    ws = wb.active
    ws.title = 'Varliklar'

    # Headers using standard Turkish names
    headers = [
        'aciklama',
        'alis_tarihi',
        'maliyet',
        'kullanilan_faydali_omur',
        'kullanilan_oran'
    ]

    # Sample data - mix of correct and incorrect values
    sample_data = [
        # Correct entries (should be UYUMLU)
        ('Dell Latitude Dizustu Bilgisayar', '2024-01-15', 35000, 4, 25.0),
        ('Ofis Masasi - Calisma', '2023-06-01', 5500, 10, 10.0),
        ('Toyota Corolla Binek Otomobil', '2023-03-20', 850000, 5, 20.0),
        ('HP LaserJet Yazici', '2024-02-10', 15000, 5, 20.0),
        ('Ofis Sandalyesi Ergonomik', '2023-09-15', 3500, 10, 10.0),

        # Incorrect entries (should be HATALI)
        ('MacBook Pro Laptop', '2024-03-01', 65000, 5, 20.0),  # Should be 4 years, 25%
        ('Volkswagen Passat Arac', '2022-11-10', 1200000, 10, 10.0),  # Should be 5 years, 20%
        ('Epson Projektor', '2023-07-22', 28000, 3, 33.33),  # Should be 5 years, 20%
        ('Server Dell PowerEdge', '2024-01-05', 120000, 3, 33.33),  # Should be 5 years, 20%

        # Ambiguous entries (should be INCELE)
        ('Elektronik ekipman', '2023-05-18', 12000, 5, 20.0),  # Too vague
        ('Genel demirbaş', '2024-04-12', 8500, 10, 10.0),  # Too vague
        ('XYZ Model ABC', '2023-08-30', 45000, 5, 20.0),  # Unknown product

        # More correct entries
        ('CAD Yazilim Lisansi', '2024-02-01', 25000, 3, 33.33),
        ('Klima Sistemi Daikin', '2023-04-15', 45000, 10, 10.0),
        ('Dosya Dolabi Metal', '2023-10-20', 4500, 10, 10.0),
        ('Forklift Toyota', '2022-12-01', 280000, 10, 10.0),

        # More incorrect entries
        ('Jenerator Dizel', '2023-02-28', 95000, 5, 20.0),  # Should be 10 years, 10%
        ('CNC Torna Tezgahi', '2022-09-10', 450000, 5, 20.0),  # Should be 10 years, 10%
    ]

    # Write headers
    for col_idx, header in enumerate(headers, 1):
        cell = ws.cell(row=1, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = header_alignment
        cell.border = thin_border

    # Write data
    for row_idx, row_data in enumerate(sample_data, 2):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    # Set column widths
    ws.column_dimensions['A'].width = 40
    ws.column_dimensions['B'].width = 15
    ws.column_dimensions['C'].width = 15
    ws.column_dimensions['D'].width = 25
    ws.column_dimensions['E'].width = 20

    # Freeze header
    ws.freeze_panes = 'A2'

    # Save
    output_path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(output_path)
    print(f"Ornek varlik listesi olusturuldu: {output_path}")


def create_client_format_example(output_path: Path) -> None:
    """Create an example with non-standard column names to test normalization."""
    wb = Workbook()

    # Define styles
    header_font = Font(bold=True, color='FFFFFF')
    header_fill = PatternFill(start_color='7B1FA2', end_color='7B1FA2', fill_type='solid')
    thin_border = Border(
        left=Side(style='thin'),
        right=Side(style='thin'),
        top=Side(style='thin'),
        bottom=Side(style='thin')
    )

    ws = wb.active
    ws.title = 'Sabit Kiymetler'

    # Non-standard headers (to test synonym matching)
    headers = [
        'Sabit Kiymet Tanimi',       # -> aciklama
        'Satin Alma Tarihi',          # -> alis_tarihi
        'Alis Bedeli (TL)',           # -> maliyet
        'Ekonomik Omur (Yil)',        # -> kullanilan_faydali_omur
        'Yillik Amortisman %'         # -> kullanilan_oran
    ]

    # Sample data
    sample_data = [
        ('HP EliteBook Laptop', '15.01.2024', '42.500,00', 4, '25'),
        ('Toplanti Masasi', '01.03.2023', '8.750,00', 10, '10'),
        ('Ford Focus Binek', '20.06.2023', '925.000,00', 5, '20'),
    ]

    # Add some blank rows at top (to test header detection)
    ws.cell(row=1, column=1, value='SABIT KIYMET LISTESI')
    ws.cell(row=2, column=1, value='Tarih: 2024')
    ws.cell(row=3, column=1, value='')  # Empty row

    # Write headers at row 4
    for col_idx, header in enumerate(headers, 1):
        cell = ws.cell(row=4, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.border = thin_border

    # Write data starting at row 5
    for row_idx, row_data in enumerate(sample_data, 5):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    # Set column widths
    ws.column_dimensions['A'].width = 30
    ws.column_dimensions['B'].width = 20
    ws.column_dimensions['C'].width = 18
    ws.column_dimensions['D'].width = 22
    ws.column_dimensions['E'].width = 20

    # Save
    output_path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(output_path)
    print(f"Ornek musteri formati olusturuldu: {output_path}")


def main():
    """Create all templates."""
    tool_root = Path(__file__).parent
    templates_dir = tool_root / 'templates'

    print("\nSablonlar olusturuluyor...\n")

    # Create rules template
    create_rules_template(templates_dir / 'rules_amortisman.xlsx')

    # Create standard assets template
    create_assets_template(templates_dir / 'company_assets.xlsx')

    # Create non-standard format example
    create_client_format_example(templates_dir / 'example_client_format.xlsx')

    print(f"\nTum sablonlar olusturuldu: {templates_dir}")
    print("\nKullanim:")
    print("  python run_audit.py templates/company_assets.xlsx")
    print("  python run_audit.py templates/example_client_format.xlsx")


if __name__ == '__main__':
    main()
