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
