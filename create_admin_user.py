# create_admin_user.py

from database import SessionLocal
from models.user import User
from passlib.hash import bcrypt

# Oturum aç
session = SessionLocal()

# Admin kullanıcı zaten var mı kontrol et
existing = session.query(User).filter(User.username == "admin").first()

if not existing:
    admin = User(
        username="admin",
        email="admin@example.com",  # ✅ Zorunlu alan
        hashed_password=bcrypt.hash("adminpass"),
        role="admin"
    )
    session.add(admin)
    session.commit()
    print("✅ Admin kullanıcı başarıyla oluşturuldu.")
else:
    print("⚠️ Admin kullanıcı zaten mevcut.")

session.close()
