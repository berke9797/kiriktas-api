#!/bin/bash

echo "📁 Klasörler oluşturuluyor..."
mkdir -p kiriktas-faturalama/backend/{routes,models,schemas,utils,security}

cd kiriktas-faturalama/backend || exit

echo "🔧 main.py yazılıyor..."
cat <<EOF > main.py
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from routes.fatura import fatura_router
from routes.auth import auth_router

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(fatura_router, prefix="/fatura", tags=["Faturalar"])
app.include_router(auth_router, prefix="/auth", tags=["Auth"])

@app.get("/")
def root():
    return {"message": "Kırıktaş API Sistemi Aktif"}
EOF

echo "🧾 requirements.txt yazılıyor..."
cat <<EOF > requirements.txt
fastapi
uvicorn
sqlalchemy
pydantic
python-jose
passlib[bcrypt]
python-multipart
EOF

echo "⚙️ init_db.py yazılıyor..."
cat <<EOF > init_db.py
from models.models import Base
from sqlalchemy import create_engine

engine = create_engine("sqlite:///faturalar.db")
Base.metadata.create_all(engine)
print("✅ Veritabanı oluşturuldu.")
EOF

echo "📦 Basit XML parser yazılıyor..."
mkdir -p utils
cat <<EOF > utils/xml_parser.py
import xml.etree.ElementTree as ET

def parse_invoice(xml_bytes):
    root = ET.fromstring(xml_bytes)
    ns = {"cbc": "urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2"}
    return {
        "uuid": root.findtext(".//cbc:UUID", namespaces=ns),
        "tarih": root.findtext(".//cbc:IssueDate", namespaces=ns),
        "tip": root.findtext(".//cbc:InvoiceTypeCode", namespaces=ns),
        "senaryo": root.findtext(".//cbc:ProfileID", namespaces=ns)
    }
EOF

echo "🛠️ Fatura route'u yazılıyor..."
mkdir -p routes
cat <<EOF > routes/fatura.py
from fastapi import APIRouter, UploadFile, File
from utils.xml_parser import parse_invoice

fatura_router = APIRouter()

@fatura_router.post("/upload")
async def upload_fatura(file: UploadFile = File(...)):
    contents = await file.read()
    parsed = parse_invoice(contents)
    return {"parsed": parsed}
EOF

echo "✅ Venv kuruluyor ve başlatılıyor..."
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt

echo "🚀 Uvicorn başlatılıyor..."
uvicorn main:app --host 0.0.0.0 --port 8000
