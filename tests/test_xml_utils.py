"""
XML işleme fonksiyonları testleri
"""
import pytest
import os
from datetime import datetime
from utils.xml_utils import (
    parse_e_invoice_xml,
    generate_gib_submission_xml
)

# Örnek e-fatura XML içeriği
SAMPLE_EINVOICE_XML = """<?xml version="1.0" encoding="UTF-8"?>
<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2" xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2" xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2" xmlns:ext="urn:oasis:names:specification:ubl:schema:xsd:CommonExtensionComponents-2">
    <cbc:UBLVersionID>2.1</cbc:UBLVersionID>
    <cbc:CustomizationID>TR1.2</cbc:CustomizationID>
    <cbc:ProfileID>TICARIFATURA</cbc:ProfileID>
    <cbc:ID>ABC2023000000001</cbc:ID>
    <cbc:CopyIndicator>false</cbc:CopyIndicator>
    <cbc:IssueDate>2023-01-15</cbc:IssueDate>
    <cbc:IssueTime>14:30:00</cbc:IssueTime>
    <cbc:InvoiceTypeCode>SATIS</cbc:InvoiceTypeCode>
    <cbc:DocumentCurrencyCode>TRY</cbc:DocumentCurrencyCode>
    <cbc:LineCountNumeric>1</cbc:LineCountNumeric>
    
    <cac:AccountingSupplierParty>
        <cac:Party>
            <cac:PartyIdentification>
                <cbc:ID schemeID="VKN">1234567890</cbc:ID>
            </cac:PartyIdentification>
            <cac:PartyName>
                <cbc:Name>SATICI FİRMA A.Ş.</cbc:Name>
            </cac:PartyName>
            <cac:PostalAddress>
                <cbc:StreetName>Satıcı Adres</cbc:StreetName>
                <cbc:CityName>İstanbul</cbc:CityName>
                <cac:Country>
                    <cbc:Name>Türkiye</cbc:Name>
                </cac:Country>
            </cac:PostalAddress>
            <cac:PartyTaxScheme>
                <cac:TaxScheme>
                    <cbc:Name>Beyoğlu</cbc:Name>
                </cac:TaxScheme>
            </cac:PartyTaxScheme>
        </cac:Party>
    </cac:AccountingSupplierParty>
    
    <cac:AccountingCustomerParty>
        <cac:Party>
            <cac:PartyIdentification>
                <cbc:ID schemeID="VKN">9876543210</cbc:ID>
            </cac:PartyIdentification>
            <cac:PartyName>
                <cbc:Name>ALICI FİRMA LTD. ŞTİ.</cbc:Name>
            </cac:PartyName>
            <cac:PostalAddress>
                <cbc:StreetName>Alıcı Adres</cbc:StreetName>
                <cbc:CityName>Ankara</cbc:CityName>
                <cac:Country>
                    <cbc:Name>Türkiye</cbc:Name>
                </cac:Country>
            </cac:PostalAddress>
            <cac:PartyTaxScheme>
                <cac:TaxScheme>
                    <cbc:Name>Çankaya</cbc:Name>
                </cac:TaxScheme>
            </cac:PartyTaxScheme>
        </cac:Party>
    </cac:AccountingCustomerParty>
    
    <cac:TaxTotal>
        <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
        <cac:TaxSubtotal>
            <cbc:TaxableAmount currencyID="TRY">1000.00</cbc:TaxableAmount>
            <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
            <cac:TaxCategory>
                <cbc:Percent>18</cbc:Percent>
                <cac:TaxScheme>
                    <cbc:Name>KDV</cbc:Name>
                    <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                </cac:TaxScheme>
            </cac:TaxCategory>
        </cac:TaxSubtotal>
    </cac:TaxTotal>
    
    <cac:LegalMonetaryTotal>
        <cbc:LineExtensionAmount currencyID="TRY">1000.00</cbc:LineExtensionAmount>
        <cbc:TaxExclusiveAmount currencyID="TRY">1000.00</cbc:TaxExclusiveAmount>
        <cbc:TaxInclusiveAmount currencyID="TRY">1180.00</cbc:TaxInclusiveAmount>
        <cbc:PayableAmount currencyID="TRY">1180.00</cbc:PayableAmount>
    </cac:LegalMonetaryTotal>
    
    <cac:InvoiceLine>
        <cbc:ID>1</cbc:ID>
        <cbc:InvoicedQuantity unitCode="EA">1</cbc:InvoicedQuantity>
        <cbc:LineExtensionAmount currencyID="TRY">1000.00</cbc:LineExtensionAmount>
        <cac:Item>
            <cbc:Name>Test Ürün</cbc:Name>
            <cbc:Description>Test Ürün Açıklaması</cbc:Description>
        </cac:Item>
        <cac:Price>
            <cbc:PriceAmount currencyID="TRY">1000.00</cbc:PriceAmount>
        </cac:Price>
        <cac:TaxTotal>
            <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
            <cac:TaxSubtotal>
                <cbc:TaxableAmount currencyID="TRY">1000.00</cbc:TaxableAmount>
                <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
                <cac:TaxCategory>
                    <cbc:Percent>18</cbc:Percent>
                    <cac:TaxScheme>
                        <cbc:Name>KDV</cbc:Name>
                        <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                    </cac:TaxScheme>
                </cac:TaxCategory>
            </cac:TaxSubtotal>
        </cac:TaxTotal>
    </cac:InvoiceLine>
</Invoice>
"""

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

class MockRefundRequest:
    """Test için sahte KDV iadesi talebi sınıfı"""
    def __init__(self, **kwargs):
        self.customer = None
        self.included_invoices = []
        for key, value in kwargs.items():
            setattr(self, key, value)

def test_parse_e_invoice_xml():
    """E-fatura XML'ini ayrıştırma testi"""
    # XML'i ayrıştır
    invoice_data = parse_e_invoice_xml(SAMPLE_EINVOICE_XML)
    
    # Temel fatura bilgilerini kontrol et
    assert invoice_data["invoice_number"] == "ABC2023000000001"
    assert invoice_data["issue_date"].strftime("%Y-%m-%d") == "2023-01-15"
    assert invoice_data["document_currency_code"] == "TRY"
    assert invoice_data["invoice_type_code"] == "SATIS"
    
    # Satıcı bilgilerini kontrol et
    assert invoice_data["supplier"]["name"] == "SATICI FİRMA A.Ş."
    assert invoice_data["supplier"]["tax_id"] == "1234567890"
    assert invoice_data["supplier"]["address"]["city"] == "İstanbul"
    
    # Alıcı bilgilerini kontrol et
    assert invoice_data["customer"]["name"] == "ALICI FİRMA LTD. ŞTİ."
    assert invoice_data["customer"]["tax_id"] == "9876543210"
    assert invoice_data["customer"]["address"]["city"] == "Ankara"
    
    # Vergi bilgilerini kontrol et
    assert invoice_data["tax_total"] == 180.0
    assert len(invoice_data["tax_subtotals"]) == 1
    assert invoice_data["tax_subtotals"][0]["tax_rate"] == 18.0
    assert invoice_data["tax_subtotals"][0]["tax_amount"] == 180.0
    assert invoice_data["tax_subtotals"][0]["tax_name"] == "KDV"
    
    # Fatura satırlarını kontrol et
    assert len(invoice_data["lines"]) == 1
    assert invoice_data["lines"][0]["item"]["name"] == "Test Ürün"
    assert invoice_data["lines"][0]["price"]["price_amount"] == 1000.0
    
    # Para birimi bilgilerini kontrol et
    assert invoice_data["monetary_totals"]["tax_exclusive_amount"] == 1000.0
    assert invoice_data["monetary_totals"]["tax_inclusive_amount"] == 1180.0
    assert invoice_data["monetary_totals"]["payable_amount"] == 1180.0
    
    # KDV bilgilerini kontrol et
    assert invoice_data["total_kdv"] == 180.0
    assert 18.0 in invoice_data["kdv_rates"]
    assert invoice_data["kdv_rates"][18.0] == 180.0
    assert invoice_data["is_export"] is False

def test_generate_gib_submission_xml():
    """KDV iadesi başvurusu için GİB XML oluşturma testi"""
    # Test için KDV iadesi talebi oluştur
    customer = MockCustomer(
        name="Test Müşteri A.Ş.",
        tax_id="1234567890"
    )
    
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
    
    refund_invoice1 = MockRefundInvoice(
        id=1,
        invoice_id=1,
        refund_type="full",
        refund_amount=180,
        invoice=invoice1
    )
    
    refund_invoice2 = MockRefundInvoice(
        id=2,
        invoice_id=2,
        refund_type="partial",
        refund_amount=180,
        invoice=invoice2
    )
    
    refund_request = MockRefundRequest(
        id=1,
        reference_number="KDV-20230215-123456",
        customer=customer,
        tax_period_start=datetime(2023, 1, 1),
        tax_period_end=datetime(2023, 1, 31),
        total_refund_amount=360,
        included_invoices=[refund_invoice1, refund_invoice2]
    )
    
    # XML oluştur
    xml_str = generate_gib_submission_xml(refund_request)
    
    # XML yapısını kontrol et
    assert "<?xml version=" in xml_str
    assert "<KDVIadeTalebi>" in xml_str
    assert "<VergiNo>1234567890</VergiNo>" in xml_str
    assert "<ReferansNo>KDV-20230215-123456</ReferansNo>" in xml_str
    assert "<Donem>202301</Donem>" in xml_str
    assert "<ToplamIadeTutari>360</ToplamIadeTutari>" in xml_str
    assert "<FaturaNo>INV-2023-001</FaturaNo>" in xml_str
    assert "<FaturaNo>INV-2023-002</FaturaNo>" in xml_str
    assert "<IadeTuru>full</IadeTuru>" in xml_str
    assert "<IadeTuru>partial</IadeTuru>" in xml_str
    assert "<IadeTutari>180</IadeTutari>" in xml_str

if __name__ == "__main__":
    pytest.main(["-v", "test_xml_utils.py"])
