from models.user import User
from database import db_session

def create_admin_user():
    with db_session() as db:
        # Önceden var mı kontrol et
        if not db.query(User).filter(User.email == 'admin@example.com').first():
            admin = User(
                email='admin@example.com',
                hashed_password=User.get_password_hash('Admin1234!'),
                full_name='Admin User',
                role='admin',
                is_active=True
            )
            db.add(admin)
            db.commit()
            print('✅ Admin kullanıcısı oluşturuldu')
        else:
            print('✅ Admin kullanıcısı zaten var')

if __name__ == "__main__":
    try:
        create_admin_user()
    except Exception as e:
        print(f'❌ Hata: {e}')
