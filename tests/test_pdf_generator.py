"""
PDF form şablonları testleri
"""
import os
import pytest
from datetime import datetime, timedelta
from utils.pdf_generator import (
    format_currency,
    format_date,
    generate_refund_application_form,
    generate_refund_checklist
)

class MockCustomer:
    """Test için sahte müşteri sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockInvoice:
    """Test için sahte fatura sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundInvoice:
    """Test için sahte KDV iadesi faturası sınıfı"""
    def __init__(self, **kwargs):
        self.invoice = None
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundStep:
    """Test için sahte KDV iadesi adımı sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundRequest:
    """Test için sahte KDV iadesi talebi sınıfı"""
    def __init__(self, **kwargs):
        self.customer = None
        self.included_invoices = []
        self.steps = []
        for key, value in kwargs.items():
            setattr(self, key, value)

def test_format_currency():
    """Para birimi formatı testi"""
    assert format_currency(1000) == "1.000,00 ₺"
    assert format_currency(1234.56) == "1.234,56 ₺"
    assert format_currency(0) == "0,00 ₺"
    assert format_currency(None) == "0,00 ₺"

def test_format_date():
    """Tarih formatı testi"""
    date = datetime(2023, 1, 15)
    assert format_date(date) == "15/01/2023"
    assert format_date("2023-01-15") == "15/01/2023"
    assert format_date(None) == ""
    assert format_date("invalid") == "invalid"

def create_test_refund_request():
    """Test için örnek KDV iadesi talebi oluşturur"""
    # Müşteri
    customer = MockCustomer(
        name="Test Müşteri A.Ş.",
        tax_id="1234567890",
        address="Test Adres, No:1",
        city="İstanbul",
        phone="0212 123 45 67",
        email="test@example.com"
    )
    
    # Faturalar
    invoice1 = MockInvoice(
        id=1,
        invoice_number="INV-2023-001",
        issue_date=datetime(2023, 1, 15),
        total_amount=1000,
        total_tax=180
    )
    
    invoice2 = MockInvoice(
        id=2,
        invoice_number="INV-2023-002",
        issue_date=datetime(2023, 1, 20),
        total_amount=2000,
        total_tax=360
    )
    
    # KDV iadesi faturaları
    refund_invoice1 = MockRefundInvoice(
        id=1,
        invoice_id=1,
        refund_type="full",
        refund_amount=180,
        is_verified=True,
        invoice=invoice1
    )
    
    refund_invoice2 = MockRefundInvoice(
        id=2,
        invoice_id=2,
        refund_type="partial",
        refund_amount=180,
        is_verified=False,
        invoice=invoice2
    )
    
    # KDV iadesi adımları
    steps = [
        MockRefundStep(
            id=1,
            step_name="Faturaların doğrulanması",
            step_order=1,
            is_completed=True,
            completion_date=datetime.now() - timedelta(days=2)
        ),
        MockRefundStep(
            id=2,
            step_name="Belgelerin hazırlanması",
            step_order=2,
            is_completed=False,
            deadline_date=datetime.now() + timedelta(days=5)
        ),
        MockRefundStep(
            id=3,
            step_name="Başvuru formunun doldurulması",
            step_order=3,
            is_completed=False,
            deadline_date=datetime.now() + timedelta(days=10)
        )
    ]
    
    # KDV iadesi talebi
    refund_request = MockRefundRequest(
        id=1,
        reference_number="KDV-20230215-123456",
        customer=customer,
        tax_period_start=datetime(2023, 1, 1),
        tax_period_end=datetime(2023, 1, 31),
        total_refund_amount=360,
        status="pending",
        created_at=datetime.now() - timedelta(days=5),
        submission_date=datetime.now() - timedelta(days=3),
        included_invoices=[refund_invoice1, refund_invoice2],
        steps=steps
    )
    
    return refund_request

@pytest.mark.skip("PDF oluşturma testi, manuel çalıştırılmalı")
def test_generate_refund_application_form():
    """KDV iadesi başvuru formu oluşturma testi"""
    refund_request = create_test_refund_request()
    
    # Geçici dizin oluştur
    os.makedirs("tmp", exist_ok=True)
    output_path = "tmp/test_application_form.pdf"
    
    # PDF oluştur
    pdf_path = generate_refund_application_form(refund_request, output_path)
    
    # Dosyanın varlığını kontrol et
    assert os.path.exists(pdf_path)
    assert os.path.getsize(pdf_path) > 0
    
    print(f"PDF oluşturuldu: {pdf_path}")

@pytest.mark.skip("PDF oluşturma testi, manuel çalıştırılmalı")
def test_generate_refund_checklist():
    """KDV iadesi kontrol listesi oluşturma testi"""
    refund_request = create_test_refund_request()
    
    # Geçici dizin oluştur
    os.makedirs("tmp", exist_ok=True)
    output_path = "tmp/test_checklist.pdf"
    
    # PDF oluştur
    pdf_path = generate_refund_checklist(refund_request, output_path)
    
    # Dosyanın varlığını kontrol et
    assert os.path.exists(pdf_path)
    assert os.path.getsize(pdf_path) > 0
    
    print(f"PDF oluşturuldu: {pdf_path}")

if __name__ == "__main__":
    pytest.main(["-v", "test_pdf_generator.py"])
