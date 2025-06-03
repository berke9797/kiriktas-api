from fastapi import APIRouter, UploadFile, File
from utils.xml_parser import parse_invoice

fatura_router = APIRouter()

@fatura_router.post("/upload")
async def upload_fatura(file: UploadFile = File(...)):
    contents = await file.read()
    parsed = parse_invoice(contents)
    return {"parsed": parsed}
