"""
KDV hesaplama fonksiyonları testleri
"""
import pytest
from datetime import datetime, timedelta
from utils.kdv_utils import (
    calculate_refund_amount,
    detect_invoice_type,
    get_kdv_iade_orani,
    validate_refund_eligibility,
    group_invoices_by_period
)

class MockInvoice:
    """Test için sahte fatura sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

def test_detect_invoice_type():
    """Fatura türü algılama testi"""
    # İhracat faturası - invoice_type ile
    invoice1 = MockInvoice(invoice_type="export")
    assert detect_invoice_type(invoice1) == "export"
    
    # İhracat faturası - açıklama ile
    invoice2 = MockInvoice(description="Bu bir ihracat faturasıdır")
    assert detect_invoice_type(invoice2) == "export"
    
    # İhracat faturası - fatura numarası ile
    invoice3 = MockInvoice(invoice_number="EXP-2023-001")
    assert detect_invoice_type(invoice3) == "export"
    
    # Özel durum faturası
    invoice4 = MockInvoice(invoice_number="TEK-2023-001")
    assert detect_invoice_type(invoice4) == "special"
    
    # Standart fatura
    invoice5 = MockInvoice(invoice_number="INV-2023-001")
    assert detect_invoice_type(invoice5) == "standard"

def test_get_kdv_iade_orani():
    """KDV iade oranı hesaplama testi"""
    assert get_kdv_iade_orani("export") == 1.0  # İhracat = %100
    assert get_kdv_iade_orani("special") == 0.9  # Özel durum = %90
    assert get_kdv_iade_orani("standard") == 0.5  # Standart = %50

def test_calculate_refund_amount():
    """KDV iade tutarı hesaplama testi"""
    # KDV tutarı ile - tam iade (ihracat)
    invoice1 = MockInvoice(total_tax=1000, invoice_type="export")
    assert calculate_refund_amount(invoice1, "full") == 1000  # %100
    
    # KDV tutarı ile - tam iade (standart)
    invoice2 = MockInvoice(total_tax=1000, invoice_type="standard")
    assert calculate_refund_amount(invoice2, "full") == 500  # %50
    
    # KDV tutarı ile - kısmi iade
    invoice3 = MockInvoice(total_tax=1000)
    assert calculate_refund_amount(invoice3, "partial") == 500  # %50
    
    # Toplam tutar ile (KDV dahil varsayılır)
    invoice4 = MockInvoice(total_amount=1180)  # KDV %18 varsayılır
    assert calculate_refund_amount(invoice4, "full") == 90  # 1180 - (1180/1.18) = 180, %50 = 90

def test_validate_refund_eligibility():
    """KDV iade uygunluğu testi"""
    today = datetime.now().date()
    
    # Geçerli fatura
    invoice1 = MockInvoice(
        issue_date=today - timedelta(days=30),
        status="paid",
        total_tax=1000
    )
    is_eligible, message = validate_refund_eligibility(invoice1)
    assert is_eligible is True
    
    # Eski fatura (5 yıldan eski)
    invoice2 = MockInvoice(
        issue_date=today.replace(year=today.year - 6),
        status="paid",
        total_tax=1000
    )
    is_eligible, message = validate_refund_eligibility(invoice2)
    assert is_eligible is False
    assert "5 yıldan eski" in message
    
    # Ödenmemiş fatura
    invoice3 = MockInvoice(
        issue_date=today - timedelta(days=30),
        status="draft",
        total_tax=1000
    )
    is_eligible, message = validate_refund_eligibility(invoice3)
    assert is_eligible is False
    assert "ödenmiş faturalar" in message
    
    # KDV'siz fatura
    invoice4 = MockInvoice(
        issue_date=today - timedelta(days=30),
        status="paid",
        total_tax=0
    )
    is_eligible, message = validate_refund_eligibility(invoice4)
    assert is_eligible is False
    assert "KDV tutarı bulunmamaktadır" in message

def test_group_invoices_by_period():
    """Faturaları dönemlere göre gruplama testi"""
    invoices = [
        MockInvoice(
            id=1,
            issue_date=datetime(2023, 1, 15),
            total_amount=1000
        ),
        MockInvoice(
            id=2,
            issue_date=datetime(2023, 1, 20),
            total_amount=2000
        ),
        MockInvoice(
            id=3,
            issue_date=datetime(2023, 2, 10),
            total_amount=3000
        ),
        MockInvoice(
            id=4,
            issue_date=datetime(2023, 4, 5),
            total_amount=4000
        )
    ]
    
    # Aylık gruplama
    monthly = group_invoices_by_period(invoices, "monthly")
    assert len(monthly) == 3
    assert "2023-01" in monthly
    assert "2023-02" in monthly
    assert "2023-04" in monthly
    assert len(monthly["2023-01"]) == 2
    assert monthly["2023-01"][0].id == 1
    assert monthly["2023-01"][1].id == 2
    
    # Üç aylık gruplama
    quarterly = group_invoices_by_period(invoices, "quarterly")
    assert len(quarterly) == 2
    assert "2023-Q1" in quarterly
    assert "2023-Q2" in quarterly
    assert len(quarterly["2023-Q1"]) == 3
    assert quarterly["2023-Q1"][0].id == 1
    assert quarterly["2023-Q1"][1].id == 2
    assert quarterly["2023-Q1"][2].id == 3
    
    # Yıllık gruplama
    yearly = group_invoices_by_period(invoices, "yearly")
    assert len(yearly) == 1
    assert "2023" in yearly
    assert len(yearly["2023"]) == 4

if __name__ == "__main__":
    pytest.main(["-v", "test_kdv_utils.py"])
