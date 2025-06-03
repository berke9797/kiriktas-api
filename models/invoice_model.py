from sqlalchemy import Column, Integer, String, Float, DateTime, ForeignKey, JSON
from database import Base
from sqlalchemy.orm import relationship
from datetime import datetime

class Invoice(Base):
    __tablename__ = "invoices"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"))
    fatura_no = Column(String, index=True)
    tarih = Column(String)
    satici_unvan = Column(String)
    alici_unvan = Column(String)
    toplam_tutar = Column(Float)
    parabirimi = Column(String)
    yuklenme_tarihi = Column(DateTime, default=datetime.utcnow)
    satirlar = Column(JSON)  # 👈 yeni eklendi

    user = relationship("User", back_populates="invoices")
