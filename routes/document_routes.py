from fastapi import APIRouter, Depends, HTTPException, status, File, UploadFile, Form
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session
from typing import List, Optional
import os
import uuid
import shutil
from datetime import datetime

from database import get_db
from models.document import Document
from security.token_guard import require_token_not_blacklisted

router = APIRouter()

# Dosya yükleme klasörü
UPLOAD_DIR = "uploads"
if not os.path.exists(UPLOAD_DIR):
    os.makedirs(UPLOAD_DIR)

@router.post("/upload")
async def upload_document(
    file: UploadFile = File(...),
    entity_type: str = Form(...),
    entity_id: int = Form(...),
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Dosya yükler ve belge kaydı oluşturur
    - Dosya, benzersiz bir isimle kaydedilir
    - Belge kaydı, dosya bilgileri ve ilişkili varlık bilgileriyle oluşturulur
    """
    # Dosya boyutunu kontrol et (örn. 10MB limit)
    file_size_limit = 10 * 1024 * 1024  # 10MB
    file.file.seek(0, os.SEEK_END)
    file_size = file.file.tell()
    file.file.seek(0)
    
    if file_size > file_size_limit:
        raise HTTPException(status_code=400, detail="Dosya boyutu 10MB'yi aşamaz")
    
    # Dosya uzantısını al
    _, file_extension = os.path.splitext(file.filename)
    
    # Benzersiz dosya adı oluştur
    unique_filename = f"{entity_type}_{entity_id}_{uuid.uuid4().hex}{file_extension}"
    
    # Dosyayı kaydet
    file_path = os.path.join(UPLOAD_DIR, unique_filename)
    
    try:
        with open(file_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Dosya kaydedilirken hata oluştu: {str(e)}")
    
    # Belge kaydı oluştur
    document = Document(
        filename=unique_filename,
        original_filename=file.filename,
        path=file_path,
        mime_type=file.content_type or "application/octet-stream",
        size=file_size,
        entity_type=entity_type,
        entity_id=entity_id,
        uploaded_by=int(current_user_id)
    )
    
    db.add(document)
    db.commit()
    db.refresh(document)
    
    return {
        "id": document.id,
        "filename": document.filename,
        "original_filename": document.original_filename,
        "mime_type": document.mime_type,
        "size": document.size,
        "entity_type": document.entity_type,
        "entity_id": document.entity_id,
        "upload_date": document.upload_date
    }

@router.get("/{document_id}")
async def download_document(
    document_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belgeyi indirir
    - Belge dosyası, orijinal dosya adıyla indirilir
    """
    document = db.query(Document).filter(Document.id == document_id).first()
    if not document:
        raise HTTPException(status_code=404, detail="Belge bulunamadı")
    
    if not os.path.exists(document.path):
        raise HTTPException(status_code=404, detail="Belge dosyası bulunamadı")
    
    return FileResponse(
        path=document.path,
        filename=document.original_filename,
        media_type=document.mime_type
    )

@router.get("/", response_model=List[dict])
async def list_documents(
    entity_type: Optional[str] = None,
    entity_id: Optional[int] = None,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belgeleri listeler
    - Filtreler: varlık türü, varlık ID'si
    """
    query = db.query(Document)
    
    if entity_type:
        query = query.filter(Document.entity_type == entity_type)
    
    if entity_id:
        query = query.filter(Document.entity_id == entity_id)
    
    documents = query.all()
    
    # Belge detaylarını döndür
    return [
        {
            "id": doc.id,
            "filename": doc.filename,
            "original_filename": doc.original_filename,
            "mime_type": doc.mime_type,
            "size": doc.size,
            "entity_type": doc.entity_type,
            "entity_id": doc.entity_id,
            "upload_date": doc.upload_date
        }
        for doc in documents
    ]

@router.delete("/{document_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_document(
    document_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belgeyi siler
    - Hem belge kaydı hem de dosya silinir
    """
    document = db.query(Document).filter(Document.id == document_id).first()
    if not document:
        raise HTTPException(status_code=404, detail="Belge bulunamadı")
    
    # Dosyayı sil
    if os.path.exists(document.path):
        try:
            os.remove(document.path)
        except Exception as e:
            # Dosya silinemedi, ama işleme devam et
            pass
    
    # Belge kaydını sil
    db.delete(document)
    db.commit()
    
    return None
