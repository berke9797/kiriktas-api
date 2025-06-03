from fastapi import Depends, HTTPException
from models.user import User
from dependencies import get_current_user

def require_admin(user: User = Depends(get_current_user)):
    print("🔐 require_admin() çalıştı, kullanıcı:", user.email)
    if user.role != "admin":
        print("⛔ Admin değil:", user.role)
        raise HTTPException(status_code=403, detail="Yetkisiz erişim")
    print("🟢 Admin erişimi verildi")
    return user

