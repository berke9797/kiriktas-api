#!/bin/bash
# test_taxrefund_module.sh
# KDV İadesi modülünü test eden script

# Renk tanımlamaları
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Log dosyası
LOG_FILE="taxrefund_test_results.log"
echo "Kiriktas API KDV İadesi Modülü Test Sonuçları - $(date)" > $LOG_FILE

# Test fonksiyonu
test_endpoint() {
    local endpoint=$1
    local method=${2:-GET}
    local data=$3
    local token=$4
    local expected_status=${5:-200}
    
    echo -e "${YELLOW}Test ediliyor: $method $endpoint${NC}"
    
    # Headers oluştur
    headers=""
    if [ ! -z "$token" ]; then
        headers="-H \"Authorization: Bearer $token\""
    fi
    
    if [ "$method" == "GET" ]; then
        cmd="curl -s -o response.txt -w '%{http_code}' $headers $endpoint"
    else
        headers="$headers -H \"Content-Type: application/json\""
        cmd="curl -s -o response.txt -w '%{http_code}' -X $method $headers -d '$data' $endpoint"
    fi
    
    # Komut çalıştırılır
    status_code=$(eval $cmd)
    
    # Sonuç kontrolü
    if [ "$status_code" -eq "$expected_status" ]; then
        echo -e "${GREEN}✅ Başarılı! Status: $status_code${NC}"
        echo "[$method $endpoint] - Başarılı (Status: $status_code)" >> $LOG_FILE
        cat response.txt >> $LOG_FILE
        echo "" >> $LOG_FILE
        return 0
    else
        echo -e "${RED}❌ Başarısız! Beklenen: $expected_status, Alınan: $status_code${NC}"
        echo "[$method $endpoint] - Başarısız (Beklenen: $expected_status, Alınan: $status_code)" >> $LOG_FILE
        cat response.txt >> $LOG_FILE
        echo "" >> $LOG_FILE
        return 1
    fi
}

# Test başlangıcı
echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}      Kiriktas API KDV İadesi Modülü Testi      ${NC}"
echo -e "${BLUE}================================================${NC}"

API_URL="http://localhost:8001"
API_PREFIX="/api/v1"

# 0. Token almak için giriş yap
echo -e "\n${YELLOW}0. Test Kullanıcısı ile Giriş${NC}"
login_response=$(curl -s -X POST "$API_URL$API_PREFIX/auth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=test@example.com&password=Test1234!")

TOKEN=$(echo "$login_response" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
    echo -e "${RED}❌ Token alınamadı! Testlere devam edilemiyor.${NC}"
    echo "Token alınamadı! Testlere devam edilemiyor." >> $LOG_FILE
    exit 1
else
    echo -e "${GREEN}✅ Token alındı: ${TOKEN:0:20}...${NC}"
    echo "Token alındı: ${TOKEN:0:20}..." >> $LOG_FILE
fi

# 1. KDV İadesi Modülü Durumu
echo -e "\n${YELLOW}1. KDV İadesi Modülü Durumu${NC}"
test_endpoint "$API_URL$API_PREFIX/taxrefunds/status" "GET" "" "$TOKEN"

# 2. KDV İadesi Listesi
echo -e "\n${YELLOW}2. KDV İadesi Listesi${NC}"
test_endpoint "$API_URL$API_PREFIX/taxrefunds" "GET" "" "$TOKEN"

# 3. Yeni KDV İadesi Talebi Oluşturma
echo -e "\n${YELLOW}3. Yeni KDV İadesi Talebi Oluşturma${NC}"
new_request_data='{
    "title": "Test KDV İadesi",
    "description": "Test amaçlı KDV iadesi talebi",
    "tax_period": "2025-Q1",
    "total_amount": 5000.75,
    "tax_amount": 900.13,
    "customer_id": 1
}'
test_endpoint "$API_URL$API_PREFIX/taxrefunds" "POST" "$new_request_data" "$TOKEN"

# 4. KDV İadesi Detayı
echo -e "\n${YELLOW}4. KDV İadesi Detayı${NC}"
# Response'tan request ID'yi çıkarmaya çalış
REQUEST_ID=$(cat response.txt | grep -o '"id":[0-9]*' | head -1 | cut -d':' -f2)

# Eğer request ID alınamazsa default olarak 1 kullan
if [ -z "$REQUEST_ID" ]; then
    REQUEST_ID=1
    echo -e "${YELLOW}⚠️ Request ID alınamadı, varsayılan olarak 1 kullanılıyor${NC}"
else
    echo -e "${GREEN}✅ Request ID alındı: $REQUEST_ID${NC}"
fi

test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID" "GET" "" "$TOKEN"

# 5. KDV İadesine Fatura Ekleme
echo -e "\n${YELLOW}5. KDV İadesine Fatura Ekleme${NC}"
invoice_data='{
    "invoice_number": "A12345",
    "invoice_date": "2025-03-15",
    "vendor_name": "Test Satıcı",
    "vendor_tax_id": "1234567890",
    "total_amount": 2500.50,
    "tax_amount": 450.09,
    "description": "Test faturası"
}'
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/invoices" "POST" "$invoice_data" "$TOKEN"

# 6. KDV İadesi Faturalarını Görüntüleme
echo -e "\n${YELLOW}6. KDV İadesi Faturalarını Görüntüleme${NC}"
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/invoices" "GET" "" "$TOKEN"

# 7. KDV İadesi Fatura Detayı
echo -e "\n${YELLOW}7. KDV İadesi Fatura Detayı${NC}"
# Varsayılan fatura ID
INVOICE_ID=1
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/invoices/$INVOICE_ID" "GET" "" "$TOKEN"

# 8. KDV İadesi Durumunu Güncelleme
echo -e "\n${YELLOW}8. KDV İadesi Durumunu Güncelleme${NC}"
status_data='{
    "status": "Onay Bekliyor",
    "notes": "Evraklar kontrol edildi, onay bekleniyor"
}'
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/status" "PUT" "$status_data" "$TOKEN"

# 9. KDV İadesi Onaylama
echo -e "\n${YELLOW}9. KDV İadesi Onaylama${NC}"
approve_data='{
    "notes": "KDV iadesi onaylanmıştır"
}'
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/approve" "POST" "$approve_data" "$TOKEN"

# 10. KDV İadesi İstatistikleri
echo -e "\n${YELLOW}10. KDV İadesi İstatistikleri${NC}"
test_endpoint "$API_URL$API_PREFIX/taxrefunds/stats" "GET" "" "$TOKEN"

# 11. KDV İadesi Belge Yükleme (simülasyon)
echo -e "\n${YELLOW}11. KDV İadesi Belge Yükleme (simülasyon)${NC}"
document_data='{
    "name": "Fatura Belgesi",
    "document_type": "Fatura",
    "description": "Test belge açıklaması"
}'
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/documents" "POST" "$document_data" "$TOKEN"

# 12. KDV İadesi Belgeleri Görüntüleme
echo -e "\n${YELLOW}12. KDV İadesi Belgeleri Görüntüleme${NC}"
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/documents" "GET" "" "$TOKEN"

# 13. KDV İadesi Süreci Adımları
echo -e "\n${YELLOW}13. KDV İadesi Süreci Adımları${NC}"
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/steps" "GET" "" "$TOKEN"

# 14. KDV İadesi İptal Etme
echo -e "\n${YELLOW}14. KDV İadesi İptal Etme${NC}"
cancel_data='{
    "reason": "Test amaçlı iptal ediliyor",
    "notes": "İptal işlemi test amaçlıdır"
}'
test_endpoint "$API_URL$API_PREFIX/taxrefunds/$REQUEST_ID/cancel" "POST" "$cancel_data" "$TOKEN"

# Test sonuçları
echo -e "\n${BLUE}================================================${NC}"
echo -e "${BLUE}      KDV İadesi Modülü Test Sonuçları          ${NC}"
echo -e "${BLUE}================================================${NC}"
echo -e "${GREEN}Test tamamlandı!${NC}"
echo -e "${YELLOW}Log dosyası:${NC} $LOG_FILE"
echo -e "\n${YELLOW}Not:${NC} 404 hataları normal olabilir eğer ilgili endpoint henüz implement edilmemişse."
echo -e "Bu testler, KDV iadesi modülünüzün mevcut durumunu görmek için tasarlanmıştır."
echo -e "Eksik endpointleri implement ederek testlerin başarılı olmasını sağlayabilirsiniz."

# Çıkış işlemi
rm -f response.txt
