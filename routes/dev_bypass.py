from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db
from models.user import User
from security.jwt_utils import create_access_token

router = APIRouter()

@router.get("/dev/bypass-auth")
def bypass_auth(email: str, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == email).first()
    if not user:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")

    token = create_access_token({"sub": user.id, "role": user.role})
    return {"access_token": token}
