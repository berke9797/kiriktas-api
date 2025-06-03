from models.models import Base
from sqlalchemy import create_engine

engine = create_engine("sqlite:///faturalar.db")
Base.metadata.create_all(engine)
print("✅ Veritabanı oluşturuldu.")
