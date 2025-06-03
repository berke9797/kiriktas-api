#!/bin/bash
# Kiriktas API Test Scripti
# Bu script, API'nin düzgün çalıştığını test eder

# Renk tanımlamaları
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Log dosyası
LOG_FILE="test_results.log"
echo "Kiriktas API Test Sonuçları - $(date)" > $LOG_FILE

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
        return 0
    else
        echo -e "${RED}❌ Başarısız! Beklenen: $expected_status, Alınan: $status_code${NC}"
        echo "[$method $endpoint] - Başarısız (Beklenen: $expected_status, Alınan: $status_code)" >> $LOG_FILE
        cat response.txt
        echo "" >> $LOG_FILE
        echo "Yanıt:" >> $LOG_FILE
        cat response.txt >> $LOG_FILE
        echo "" >> $LOG_FILE
        return 1
    fi
}

# Test başlangıcı
echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}      Kiriktas API Test Scripti                 ${NC}"
echo -e "${BLUE}================================================${NC}"

API_URL="http://localhost:8001"

# 1. Temel API durumunu test et
echo -e "\n${YELLOW}1. Temel API Durumu${NC}"
test_endpoint "$API_URL/status"

# 2. API Dokümantasyonunu test et
echo -e "\n${YELLOW}2. API Dokümantasyonu${NC}"
test_endpoint "$API_URL/docs"

# 3. Olmayan bir endpoint'i test et (404 bekleniyor)
echo -e "\n${YELLOW}3. Olmayan Endpoint Testi${NC}"
test_endpoint "$API_URL/non-existent-endpoint" "GET" "" "" 404

# 4. Test kullanıcısı oluştur
echo -e "\n${YELLOW}4. Kullanıcı Kaydı${NC}"
test_user_email="test_$(date +%s)@example.com"
register_data="{\"email\":\"$test_user_email\",\"password\":\"Test1234!\",\"full_name\":\"Test User\"}"
test_endpoint "$API_URL/api/v1/auth/register" "POST" "$register_data"

# Token'ı kaydet
TOKEN=$(grep -o '"access_token":"[^"]*' response.txt | cut -d'"' -f4)
if [ -z "$TOKEN" ]; then
    echo -e "${RED}❌ Token alınamadı! Testlere devam edilemiyor.${NC}"
    echo "Token alınamadı! Testlere devam edilemiyor." >> $LOG_FILE
    exit 1
else
    echo -e "${GREEN}✅ Token alındı: ${TOKEN:0:20}...${NC}"
    echo "Token alındı: ${TOKEN:0:20}..." >> $LOG_FILE
fi

# 5. Kullanıcı profilini görüntüle
echo -e "\n${YELLOW}5. Kullanıcı Profili${NC}"
test_endpoint "$API_URL/api/v1/users/me" "GET" "" "$TOKEN"

# 6. Profil güncelleme
echo -e "\n${YELLOW}6. Profil Güncelleme${NC}"
update_data="{\"full_name\":\"Updated Test User\"}"
test_endpoint "$API_URL/api/v1/users/me" "PUT" "$update_data" "$TOKEN"

# 7. Admin işlemlerini test et (403 bekleniyor çünkü normal kullanıcıyız)
echo -e "\n${YELLOW}7. Admin Yetkisi Olmadan Admin İşlemi${NC}"
test_endpoint "$API_URL/api/v1/admin/users" "GET" "" "$TOKEN" 403

# 8. Şifre değiştirme
echo -e "\n${YELLOW}8. Şifre Değiştirme${NC}"
password_data="{\"current_password\":\"Test1234!\",\"new_password\":\"NewTest5678!\"}"
test_endpoint "$API_URL/api/v1/users/me/change-password" "POST" "$password_data" "$TOKEN"

# 9. Yeni şifre ile giriş
echo -e "\n${YELLOW}9. Yeni Şifre ile Giriş${NC}"
login_response=$(curl -s -X POST "$API_URL/api/v1/auth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=$test_user_email&password=NewTest5678!")

NEW_TOKEN=$(echo "$login_response" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)
if [ -z "$NEW_TOKEN" ]; then
    echo -e "${RED}❌ Yeni şifre ile giriş başarısız!${NC}"
    echo "Yeni şifre ile giriş başarısız!" >> $LOG_FILE
    echo "$login_response" >> $LOG_FILE
else
    echo -e "${GREEN}✅ Yeni şifre ile giriş başarılı!${NC}"
    echo "Yeni şifre ile giriş başarılı!" >> $LOG_FILE
    TOKEN=$NEW_TOKEN
fi

# 10. Çıkış yap
echo -e "\n${YELLOW}10. Kullanıcı Çıkışı${NC}"
test_endpoint "$API_URL/api/v1/auth/logout" "POST" "" "$TOKEN"

# 11. Çıkış sonrası token'ın geçersiz olduğunu kontrol et
echo -e "\n${YELLOW}11. Çıkış Sonrası Token Kontrolü${NC}"
test_endpoint "$API_URL/api/v1/users/me" "GET" "" "$TOKEN" 401

# Admin kullanıcısı oluştur ve test et (eğer gerekiyorsa)
create_admin_user() {
    echo -e "\n${YELLOW}Admin Kullanıcısı Oluşturuluyor...${NC}"
    python3 -c "
from models.user import User
from database import db_session
try:
    with db_session() as db:
        # Önce varsa kontrol et
        admin = db.query(User).filter(User.email == 'admin@example.com').first()
        if not admin:
            admin = User(
                email='admin@example.com', 
                hashed_password=User.get_password_hash('Admin1234!'), 
                full_name='Admin User', 
                role='admin'
            )
            db.add(admin)
            db.commit()
            print('Admin kullanıcısı oluşturuldu.')
        else:
            print('Admin kullanıcısı zaten var.')
except Exception as e:
    print(f'Hata: {e}')
"
}

test_admin_features() {
    echo -e "\n${YELLOW}12. Admin Kullanıcısı ile Giriş${NC}"
    admin_login_response=$(curl -s -X POST "$API_URL/api/v1/auth/token" \
      -H "Content-Type: application/x-www-form-urlencoded" \
      -d "username=admin@example.com&password=Admin1234!")
    
    ADMIN_TOKEN=$(echo "$admin_login_response" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)
    if [ -z "$ADMIN_TOKEN" ]; then
        echo -e "${RED}❌ Admin girişi başarısız!${NC}"
        echo "Admin girişi başarısız!" >> $LOG_FILE
        echo "$admin_login_response" >> $LOG_FILE
        return 1
    else
        echo -e "${GREEN}✅ Admin girişi başarılı!${NC}"
        echo "Admin girişi başarılı!" >> $LOG_FILE
    fi
    
    # 13. Kullanıcı listesini görüntüle
    echo -e "\n${YELLOW}13. Kullanıcı Listesi (Admin)${NC}"
    test_endpoint "$API_URL/api/v1/admin/users" "GET" "" "$ADMIN_TOKEN"
    
    # 14. Audit logları görüntüle
    echo -e "\n${YELLOW}14. Audit Logları (Admin)${NC}"
    test_endpoint "$API_URL/api/v1/admin/audit-logs" "GET" "" "$ADMIN_TOKEN"
    
    # 15. Admin çıkışı
    echo -e "\n${YELLOW}15. Admin Çıkışı${NC}"
    test_endpoint "$API_URL/api/v1/auth/logout" "POST" "" "$ADMIN_TOKEN"
}

# Admin testlerini çalıştır
echo -e "\n${YELLOW}Admin Testleri Çalıştırılıyor...${NC}"
create_admin_user
test_admin_features

# Temizlik
rm -f response.txt

# Test sonuçları
echo -e "\n${BLUE}================================================${NC}"
echo -e "${BLUE}      Kiriktas API Test Sonuçları               ${NC}"
echo -e "${BLUE}================================================${NC}"
echo -e "${GREEN}Test tamamlandı!${NC}"
echo -e "${YELLOW}Log dosyası:${NC} $LOG_FILE"
