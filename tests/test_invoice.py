import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from database import Base, get_db
from main import app
import os
import tempfile

# Test veritabanı için temp dosya oluştur
db_fd, db_path = tempfile.mkstemp()
SQLALCHEMY_DATABASE_URL = f"sqlite:///{db_path}"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False}
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Test veritabanını oluştur
Base.metadata.create_all(bind=engine)

def override_get_db():
    try:
        db = TestingSessionLocal()
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db

client = TestClient(app)

def test_create_invoice():
    # Önce kullanıcı oluştur
    response = client.post(
        "/auth/register",
        json={"email": "test@example.com", "password": "password123"}
    )
    assert response.status_code == 200
    
    # Giriş yap
    response = client.post(
        "/auth/login",
        json={"username": "test@example.com", "password": "password123"}
    )
    assert response.status_code == 200
    token = response.json()["access_token"]
    
    # Fatura oluştur
    response = client.post(
        "/invoices/",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "invoice_number": "INV-2025001",
            "title": "Test Invoice",
            "description": "Test Description",
            "amount": 1000,
            "currency": "TRY"
        }
    )
    assert response.status_code == 200
    assert response.json()["invoice_number"] == "INV-2025001"
    assert response.json()["status"] == "draft"
    
    invoice_id = response.json()["id"]
    
    # Faturayı al
    response = client.get(
        f"/invoices/{invoice_id}",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["title"] == "Test Invoice"
    
    # Durumu güncelle
    response = client.put(
        f"/invoices/{invoice_id}/status?status=paid",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["status"] == "paid"
    
    # XML oluştur
    response = client.post(
        f"/invoices/{invoice_id}/generate-xml",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["xml_content"] is not None
    assert response.json()["status"] == "sent"
    
    # Faturayı sil
    response = client.delete(
        f"/invoices/{invoice_id}",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["message"] == "Fatura silindi"

def teardown_module(module):
    # Temizlik
    os.close(db_fd)
    os.unlink(db_path)
