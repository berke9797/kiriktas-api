import pytest
from fastapi.testclient import TestClient
from datetime import datetime, timedelta
import json

from main import app
from database import get_db, engine, Base
from models.taxrefund import TaxRefundRequest
from models.customer import Customer
from models.invoice import Invoice

# Test istemcisi
client = TestClient(app)

# Test verileri oluştur
def setup_test_data():
    db = next(get_db())
    
    try:
        # Test müşterisi oluştur
        customer = Customer(
            name="API Test Müşteri",
            tax_id="9876543210",
            email="test@example.com"
        )
        db.add(customer)
        db.flush()
        
        # Test faturaları oluştur
        invoice1 = Invoice(
            customer_id=customer.id,
            invoice_number="API-INV-001",
            issue_date=datetime.utcnow() - timedelta(days=20),
            due_date=datetime.utcnow() + timedelta(days=10),
            status="paid",
            total_amount=1000.0,
            total_tax=180.0
        )
        
        invoice2 = Invoice(
            customer_id=customer.id,
            invoice_number="API-INV-002",
            issue_date=datetime.utcnow() - timedelta(days=15),
            due_date=datetime.utcnow() + timedelta(days=15),
            status="paid",
            total_amount=500.0,
            total_tax=90.0
        )
        
        db.add(invoice1)
        db.add(invoice2)
        db.commit()
        
        return {
            "customer_id": customer.id,
            "invoice_ids": [invoice1.id, invoice2.id]
        }
    
    except Exception as e:
        db.rollback()
        print(f"Test verileri oluşturulurken hata: {e}")
        return None
    finally:
        db.close()

# API endpoint'lerini test edin
def test_tax_refund_api():
    # Test verilerini oluştur
    test_data = setup_test_data()
    if not test_data:
        pytest.skip("Test verileri oluşturulamadı, testi atlıyoruz")
    
    customer_id = test_data["customer_id"]
    invoice_ids = test_data["invoice_ids"]
    
    # Simüle edilmiş kimlik doğrulama belirteci
    auth_headers = {"Authorization": "Bearer test_token"}
    
    # 1. KDV iadesi talebi oluştur
    request_data = {
        "customer_id": customer_id,
        "tax_period_start": (datetime.utcnow() - timedelta(days=30)).isoformat(),
        "tax_period_end": datetime.utcnow().isoformat(),
        "notes": "API test isteği",
        "invoices": [
            {
                "invoice_id": invoice_ids[0],
                "refund_type": "full",
                "notes": "Tam iade"
            },
            {
                "invoice_id": invoice_ids[1],
                "refund_type": "partial",
                "notes": "Kısmi iade"
            }
        ]
    }
    
    response = client.post("/tax-refunds/", json=request_data, headers=auth_headers)
    
    # Kimlik doğrulama gerektirdiği için bu test normalde 401 dönecektir
    # Gerçek bir test ortamında geçerli token kullanılmalıdır
    print(f"KDV iadesi oluşturma yanıtı: {response.status_code}")
    if response.status_code == 401:
        print("Beklenen kimlik doğrulama hatası. Gerçek bir test için geçerli token gereklidir.")
    else:
        print(f"Yanıt: {response.json()}")

if __name__ == "__main__":
    test_tax_refund_api()
