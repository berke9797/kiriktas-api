import pytest
from sqlalchemy.orm import Session
from datetime import datetime, timedelta

from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep
from models.customer import Customer
from models.invoice import Invoice
from database import engine, Base, get_db

def test_create_tax_refund_models():
    # Modellerin başarıyla oluşturulduğunu doğrulayın
    try:
        Base.metadata.create_all(bind=engine)
        print("✅ KDV iadesi tabloları başarıyla oluşturuldu!")
    except Exception as e:
        print(f"❌ KDV iadesi tabloları oluşturulurken hata: {e}")
        raise

def test_tax_refund_relationships():
    # İlişkilerin doğru çalıştığını test edin
    # NOT: Bu test, veritabanında test verileri oluşturacaktır
    
    db = next(get_db())
    
    try:
        # Test müşterisi oluştur
        customer = Customer(
            name="Test Müşteri",
            tax_id="1234567890",
            email="test@example.com"
        )
        db.add(customer)
        db.flush()
        
        # Test faturası oluştur
        invoice = Invoice(
            customer_id=customer.id,
            invoice_number="TEST-INV-001",
            issue_date=datetime.utcnow() - timedelta(days=15),
            due_date=datetime.utcnow() + timedelta(days=15),
            total_amount=1000.0
        )
        db.add(invoice)
        db.flush()
        
        # KDV iadesi isteği oluştur
        refund_request = TaxRefundRequest(
            customer_id=customer.id,
            reference_number=TaxRefundRequest.generate_reference_number(customer.id),
            tax_period_start=datetime.utcnow() - timedelta(days=30),
            tax_period_end=datetime.utcnow(),
            total_refund_amount=180.0,
            status="draft"
        )
        db.add(refund_request)
        db.flush()
        
        # KDV iadesi faturası oluştur
        refund_invoice = TaxRefundInvoice(
            refund_request_id=refund_request.id,
            invoice_id=invoice.id,
            refund_type="full",
            refund_amount=180.0
        )
        db.add(refund_invoice)
        
        # KDV iadesi adımı oluştur
        refund_step = TaxRefundStep(
            refund_request_id=refund_request.id,
            step_name="Faturaların doğrulanması",
            step_order=1,
            is_completed=False
        )
        db.add(refund_step)
        db.commit()
        
        print("✅ KDV iadesi test verileri başarıyla oluşturuldu!")
        
        # Temizlik (test verilerini silmek için)
        db.delete(refund_request)  # Cascade sayesinde ilişkili kayıtlar da silinecek
        db.delete(invoice)
        db.delete(customer)
        db.commit()
        
    except Exception as e:
        db.rollback()
        print(f"❌ KDV iadesi test verileri oluşturulurken hata: {e}")
        raise
    finally:
        db.close()

# Testleri çalıştırın (eğer bu dosya doğrudan çalıştırılırsa)
if __name__ == "__main__":
    test_create_tax_refund_models()
    test_tax_refund_relationships()
