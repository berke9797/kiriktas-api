#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Creates the rules_amortisman.xlsx template for the Useful Life Audit Tool.
"""

from pathlib import Path
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Border, Side


def create_rules_template(output_path: Path) -> None:
    """Create the VUK rules template with sample data."""
    wb = Workbook()

    header_font = Font(bold=True, color='FFFFFF')
    header_fill = PatternFill(start_color='4472C4', end_color='4472C4', fill_type='solid')
    thin_border = Border(
        left=Side(style='thin'), right=Side(style='thin'),
        top=Side(style='thin'), bottom=Side(style='thin')
    )

    # VUK_LISTE sheet
    ws_vuk = wb.active
    ws_vuk.title = 'VUK_LISTE'

    vuk_headers = ['sinif', 'faydali_omur_yil']
    vuk_data = [
        ('Bilgisayar', 4),
        ('Dizustu Bilgisayar', 4),
        ('Sunucu', 5),
        ('Yazici', 5),
        ('Fotokopi Makinesi', 5),
        ('Projektor', 5),
        ('Telefon Santrali', 10),
        ('Kamera Sistemi', 5),
        ('Ofis Mobilyasi', 10),
        ('Masa', 10),
        ('Sandalye', 10),
        ('Dolap', 10),
        ('Koltuk', 10),
        ('Binek Otomobil', 5),
        ('Ticari Arac', 5),
        ('Kamyon', 5),
        ('Motosiklet', 4),
        ('Forklift', 10),
        ('Uretim Makinesi', 10),
        ('CNC Tezgahi', 10),
        ('Kompressor', 10),
        ('Jenerator', 10),
        ('Klima', 10),
        ('Asansor', 15),
        ('Bina', 50),
        ('Depo Binasi', 50),
        ('Fabrika Binasi', 50),
        ('Yazilim', 3),
        ('Lisans', 5),
        ('Patent', 10),
        ('Marka', 15),
    ]

    for col_idx, header in enumerate(vuk_headers, 1):
        cell = ws_vuk.cell(row=1, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.border = thin_border

    for row_idx, row_data in enumerate(vuk_data, 2):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws_vuk.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    ws_vuk.column_dimensions['A'].width = 25
    ws_vuk.column_dimensions['B'].width = 18
    ws_vuk.freeze_panes = 'A2'

    # MAP sheet
    ws_map = wb.create_sheet('MAP')

    map_headers = ['keyword', 'sinif', 'priority']
    map_data = [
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
        ('projeksiyon', 'Projektor', 100),
        ('santral', 'Telefon Santrali', 100),
        ('pbx', 'Telefon Santrali', 100),
        ('kamera', 'Kamera Sistemi', 100),
        ('guvenlik kamerasi', 'Kamera Sistemi', 100),
        ('cctv', 'Kamera Sistemi', 100),
        ('monitor', 'Bilgisayar', 70),
        ('ekran', 'Bilgisayar', 60),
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
        ('makine', 'Uretim Makinesi', 70),
        ('uretim', 'Uretim Makinesi', 60),
        ('cnc', 'CNC Tezgahi', 100),
        ('tezgah', 'CNC Tezgahi', 80),
        ('torna', 'CNC Tezgahi', 90),
        ('freze', 'CNC Tezgahi', 90),
        ('kompressor', 'Kompressor', 100),
        ('jenerator', 'Jenerator', 100),
        ('guc kaynagi', 'Jenerator', 80),
        ('klima', 'Klima', 100),
        ('klimatizasyon', 'Klima', 100),
        ('hvac', 'Klima', 90),
        ('asansor', 'Asansor', 100),
        ('elevator', 'Asansor', 100),
        ('bina', 'Bina', 100),
        ('yapi', 'Bina', 80),
        ('insaat', 'Bina', 70),
        ('depo', 'Depo Binasi', 100),
        ('ambar', 'Depo Binasi', 90),
        ('fabrika', 'Fabrika Binasi', 100),
        ('uretim tesisi', 'Fabrika Binasi', 100),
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

    for col_idx, header in enumerate(map_headers, 1):
        cell = ws_map.cell(row=1, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.border = thin_border

    for row_idx, row_data in enumerate(map_data, 2):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws_map.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    ws_map.column_dimensions['A'].width = 25
    ws_map.column_dimensions['B'].width = 25
    ws_map.column_dimensions['C'].width = 12
    ws_map.freeze_panes = 'A2'

    output_path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(output_path)
    print(f"Kurallar dosyasi olusturuldu: {output_path}")


def create_sample_input(output_path: Path) -> None:
    """Create a sample client input file."""
    wb = Workbook()
    ws = wb.active
    ws.title = 'Varliklar'

    header_font = Font(bold=True, color='FFFFFF')
    header_fill = PatternFill(start_color='2E7D32', end_color='2E7D32', fill_type='solid')
    thin_border = Border(
        left=Side(style='thin'), right=Side(style='thin'),
        top=Side(style='thin'), bottom=Side(style='thin')
    )

    headers = ['AÇIKLAMA', 'Süre']
    sample_data = [
        ('Dell Latitude Dizustu Bilgisayar', 4),  # Correct
        ('Ofis Masasi - Calisma', 10),            # Correct
        ('Toyota Corolla Binek Otomobil', 5),     # Correct
        ('HP LaserJet Yazici', 5),                # Correct
        ('MacBook Pro Laptop', 5),                # Wrong - should be 4
        ('Volkswagen Passat Arac', 10),           # Wrong - should be 5
        ('Epson Projektor', 3),                   # Wrong - should be 5
        ('Server Dell PowerEdge', 3),             # Wrong - should be 5
        ('Elektronik ekipman', 5),                # Ambiguous
        ('Genel demirbaş', 10),                   # Ambiguous
        ('XYZ Model ABC', 5),                     # Unknown
        ('CAD Yazilim Lisansi', 3),               # Correct
        ('Klima Sistemi Daikin', 10),             # Correct
        ('Forklift Toyota', 10),                  # Correct
        ('Jenerator Dizel', 5),                   # Wrong - should be 10
        ('CNC Torna Tezgahi', 5),                 # Wrong - should be 10
    ]

    for col_idx, header in enumerate(headers, 1):
        cell = ws.cell(row=1, column=col_idx, value=header)
        cell.font = header_font
        cell.fill = header_fill
        cell.border = thin_border

    for row_idx, row_data in enumerate(sample_data, 2):
        for col_idx, value in enumerate(row_data, 1):
            cell = ws.cell(row=row_idx, column=col_idx, value=value)
            cell.border = thin_border

    ws.column_dimensions['A'].width = 40
    ws.column_dimensions['B'].width = 10
    ws.freeze_panes = 'A2'

    output_path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(output_path)
    print(f"Ornek giris dosyasi olusturuldu: {output_path}")


if __name__ == '__main__':
    tool_root = Path(__file__).parent
    create_rules_template(tool_root / 'rules_amortisman.xlsx')
    create_sample_input(tool_root / 'sample_input.xlsx')
