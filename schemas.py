from pydantic import BaseModel, EmailStr
from typing import Optional

class TokenInput(BaseModel):
    token: str

class LoginModel(BaseModel):
    username: str
    password: str

class RegisterRequest(BaseModel):
    username: str
    email: EmailStr
    password: str
    full_name: Optional[str] = None

class EmailOnly(BaseModel):
    email: EmailStr
