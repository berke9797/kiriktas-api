# 📂 init_db.py

from database import Base
from database import engine  # ✅ Uygulamayla aynı engine kullanılıyor

if __name__ == "__main__":
    print("⛏️  Veritabanı tabloları oluşturuluyor...")
    Base.metadata.create_all(bind=engine)
    print("✅ Tablolar başarıyla oluşturuldu.")
