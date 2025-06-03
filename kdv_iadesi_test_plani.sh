#!/bin/bash

# KDV İadesi Modülü Test Planı
# Bu script, KDV İadesi Modülünün 1. günden 4. güne kadar olan geliştirmelerini test eder

echo "KDV İadesi Modülü Test Planı Başlatılıyor..."
echo "----------------------------------------------"

# Test için gerekli değişkenler
API_URL="http://localhost:8001/api/v1"

# Test token oluşturma ve alınması
echo "Test token'ı alınıyor..."
AUTH_TOKEN=$(curl -s -X POST "${API_URL}/auth/test-token" | grep -o '"access_token":"[^"]*"' | cut -d':' -f2 | tr -d '"}' | tr -d '"')

if [ -z "$AUTH_TOKEN" ]; then
  echo "Uyarı: Kimlik doğrulama token'ı alınamadı. API çağrıları başarısız olabilir."
  AUTH_TOKEN="dummy-token"
else
  echo "Test token'ı başarıyla alındı."
fi

# Test Verisi Oluşturma Fonksiyonu
generate_test_data() {
  echo "Test verileri oluşturuluyor..."
  
  # Test müşterileri oluştur
  echo "Test müşterileri oluşturuluyor..."
  curl -s -X GET "${API_URL}/test/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"generate-test-customers?count=5" -H "Authorization: Bearer ${AUTH_TOKEN}"
  
  # Test faturaları oluştur
  echo "Test faturaları oluşturuluyor..."
  curl -s -X GET "${API_URL}/test/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"generate-test-invoices?count=20" -H "Authorization: Bearer ${AUTH_TOKEN}"
  
  # Test KDV iadesi talepleri oluştur
  echo "Test KDV iadesi talepleri oluşturuluyor..."
  curl -s -X GET "${API_URL}/test/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"generate-test-refund-requests?count=5" -H "Authorization: Bearer ${AUTH_TOKEN}"
  
  echo "Test verileri başarıyla oluşturuldu."
}

# 1. GÜN TESTLERİ: Veri Modelleri ve Temel Altyapı
test_day1() {
  echo -e "\n1. GÜN TESTLERİ: Veri Modelleri ve Temel Altyapı"
  echo "---------------------------------------------"
  
  # Veritabanı modellerini kontrol et
  echo "Veritabanı modelleri test ediliyor..."
  
  # KDV iadesi listesini getir - temel CRUD işlemi testi
  echo "KDV iadesi talepleri getiriliyor..."
  response=$(curl -s -X GET "${API_URL}/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"" -H "Authorization: Bearer ${AUTH_TOKEN}")
  
  if [[ $response == *"id"* && $response == *"reference_number"* && $response == *"tax_period_start"* ]]; then
    echo "✅ Veri modeli testi başarılı: KDV iadesi talepleri başarıyla getirildi."
  else
    echo "❌ Veri modeli testi başarısız: KDV iadesi talepleri getirilemedi."
    echo "Cevap: $response"
  fi
  
  # Swagger UI kontrolü
  echo "Swagger UI test ediliyor..."
  swagger_response=$(curl -s -X GET "http://localhost:8001/docs")
  
  if [[ $swagger_response == *"swagger"* || $swagger_response == *"OpenAPI"* ]]; then
    echo "✅ Swagger UI testi başarılı: Swagger UI erişilebilir durumda."
  else
    echo "❌ Swagger UI testi başarısız: Swagger UI erişilemedi."
  fi
}

# 2. GÜN TESTLERİ: Veri Modelleri ve API Route'ları (devam)
test_day2() {
  echo -e "\n2. GÜN TESTLERİ: Veri Modelleri ve API Route'ları (devam)"
  echo "------------------------------------------------------"
  
  # Yeni bir KDV iadesi talebi oluştur
  echo "Yeni KDV iadesi talebi oluşturuluyor..."
  current_date=$(date +"%Y-%m-%d")
  end_date=$(date -d "+30 days" +"%Y-%m-%d")
  
  create_response=$(curl -s -X POST "${API_URL}/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${AUTH_TOKEN}" \
    -d "{
      \"customer_id\": 1,
      \"reference_number\": \"KDV-TEST-$(date +%s)\",
      \"tax_period_start\": \"$current_date\",
      \"tax_period_end\": \"$end_date\",
      \"description\": \"Test KDV iadesi talebi\"
    }")
  
  if [[ $create_response == *"id"* && $create_response == *"reference_number"* ]]; then
    echo "✅ CRUD işlemi testi başarılı: KDV iadesi talebi başarıyla oluşturuldu."
    # Oluşturulan talebin ID'sini al
    refund_id=$(echo $create_response | grep -o '"id":[0-9]*' | cut -d ':' -f2)
    echo "Oluşturulan KDV iadesi talebi ID: $refund_id"
  else
    echo "❌ CRUD işlemi testi başarısız: KDV iadesi talebi oluşturulamadı."
    echo "Cevap: $create_response"
    # Test için varsayılan bir ID kullan
    refund_id=1
  fi
  
  # Güncelleme işlemi
  echo "KDV iadesi talebi güncelleniyor..."
  update_response=$(curl -s -X PUT "${API_URL}/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"$refund_id" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${AUTH_TOKEN}" \
    -d "{
      \"description\": \"Güncellenmiş test KDV iadesi talebi\"
    }")
  
  if [[ $update_response == *"id"* && $update_response == *"description"* && $update_response == *"Güncellenmiş"* ]]; then
    echo "✅ Güncelleme işlemi testi başarılı: KDV iadesi talebi başarıyla güncellendi."
  else
    echo "❌ Güncelleme işlemi testi başarısız: KDV iadesi talebi güncellenemedi."
    echo "Cevap: $update_response"
  fi
  
  # Durum güncelleme işlemi
  echo "KDV iadesi talebi durumu güncelleniyor..."
  status_response=$(curl -s -X POST "${API_URL}/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"$refund_id/status" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${AUTH_TOKEN}" \
    -d "{
      \"status\": \"pending\"
    }")
  
  if [[ $status_response == *"status"* && $status_response == *"pending"* ]]; then
    echo "✅ Durum güncelleme testi başarılı: KDV iadesi talebi durumu başarıyla güncellendi."
  else
    echo "❌ Durum güncelleme testi başarısız: KDV iadesi talebi durumu güncellenemedi."
    echo "Cevap: $status_response"
  fi
}

# 3. GÜN TESTLERİ: KDV Hesaplama İşlevleri ve Form Şablonları
test_day3() {
  echo -e "\n3. GÜN TESTLERİ: KDV Hesaplama İşlevleri ve Form Şablonları"
  echo "------------------------------------------------------------"
  
  # Fatura doğrulama işlemi
  echo "Fatura doğrulama işlemi test ediliyor..."
  verify_response=$(curl -s -X POST "${API_URL}/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"1/verify-invoice/1" -H "Authorization: Bearer ${AUTH_TOKEN}")
  
  if [[ $verify_response == *"is_verified"* && $verify_response == *"true"* ]]; then
    echo "✅ Fatura doğrulama testi başarılı: Fatura başarıyla doğrulandı."
  else
    echo "❌ Fatura doğrulama testi başarısız: Fatura doğrulanamadı."
    echo "Cevap: $verify_response"
  fi
  
  # Belge oluşturma işlemi
  echo "Belge oluşturma işlemi test ediliyor..."
  docs_response=$(curl -s -X POST "${API_URL}/tax-refunds/" -H "Authorization: Bearer ${AUTH_TOKEN}"1/generate-documents" -H "Authorization: Bearer ${AUTH_TOKEN}")
  
  if [[ $docs_response == *"generated"* && $docs_response == *"documents"* ]]; then
    echo "✅ Belge oluşturma testi başarılı: Belgeler başarıyla oluşturuldu."
  else
    echo "❌ Belge oluşturma testi başarısız: Belgeler oluşturulamadı."
    echo "Cevap: $docs_response"
  fi
  
  # XML analiz işlemi (burada bir XML dosyası gerekiyor, gerçek bir test için düzenlenmeli)
  echo "XML analiz işlemi test ediliyor... (Not: Gerçek bir XML dosyası gerekiyor)"
  echo "Bu test, manuel olarak Swagger UI üzerinden veya uygun bir XML dosyası ile yapılmalıdır."
  
  # KDV hesaplama fonksiyonlarını test et (varsayılan API endpoint'i olmayabilir)
  echo "KDV hesaplama fonksiyonları, API üzerinden doğrudan test edilemiyor."
  echo "Bu test, birim testleri ile yapılmalıdır."
}

# 4. GÜN TESTLERİ: Frontend Bileşenleri
test_day4() {
  echo -e "\n4. GÜN TESTLERİ: Frontend Bileşenleri"
  echo "-------------------------------------"
  
  # Frontend bileşenlerinin varlığını kontrol et
  echo "Frontend bileşenleri kontrol ediliyor..."
  
  required_files=(
    "frontend/components/tax-refund/TaxRefundList.jsx"
    "frontend/components/tax-refund/TaxRefundDetail.jsx"
    "frontend/components/tax-refund/NewTaxRefundForm.jsx"
    "frontend/components/tax-refund/TaxRefundDashboard.jsx"
    "frontend/components/common/ConfirmModal.jsx"
    "frontend/components/common/FileUploadModal.jsx"
    "frontend/components/common/Timeline.jsx"
    "frontend/services/TaxRefundService.js"
    "frontend/services/DocumentService.js"
    "frontend/services/CustomerService.js"
    "frontend/services/InvoiceService.js"
    "frontend/utils/formatters.js"
    "frontend/routes.jsx"
  )
  
  all_files_exist=true
  
  for file in "${required_files[@]}"; do
    if [ -f "$file" ]; then
      echo "✅ $file mevcut."
    else
      echo "❌ $file bulunamadı!"
      all_files_exist=false
    fi
  done
  
  if $all_files_exist; then
    echo "✅ Frontend dosya kontrolü başarılı: Tüm bileşenler mevcut."
  else
    echo "❌ Frontend dosya kontrolü başarısız: Bazı bileşenler eksik."
  fi
  
  echo -e "\nFrontend uygulamasını manuel olarak test etmek için:"
  echo "1. Frontend geliştirme sunucusunu başlatın: npm start veya yarn start"
  echo "2. Tarayıcıda http://localhost:3000/tax-refunds adresini açın"
  echo "3. Aşağıdaki işlevleri kontrol edin:"
  echo "   - KDV iadesi taleplerinin listelenmesi"
  echo "   - Yeni KDV iadesi talebi oluşturma"
  echo "   - KDV iadesi detaylarını görüntüleme"
  echo "   - Fatura ekleme ve doğrulama"
  echo "   - Belge oluşturma ve yükleme"
  echo "   - Durum güncelleme işlemleri"
}

# Entegrasyon Testi
test_integration() {
  echo -e "\nFRONTEND ve BACKEND ENTEGRASYON TESTİ"
  echo "------------------------------------"
  
  echo "Bu test, API sunucusu ve frontend uygulamasının aynı anda çalışmasıyla gerçekleştirilmelidir."
  echo "Aşağıdaki adımları izleyin:"
  
  echo "1. API sunucusunu başlatın: uvicorn main:app --host 0.0.0.0 --port 8001 --reload"
  echo "2. Frontend geliştirme sunucusunu başlatın: npm start veya yarn start"
  echo "3. Tarayıcıda http://localhost:3000/tax-refunds adresini açın"
  echo "4. Aşağıdaki entegrasyon noktalarını test edin:"
  echo "   - Yeni KDV iadesi talebi oluşturma ve veritabanına kaydedilmesi"
  echo "   - KDV iadesi taleplerinin API'den doğru şekilde alınması ve listelenmesi"
  echo "   - Fatura ekleme, doğrulama ve KDV hesaplama işlemlerinin doğru çalışması"
  echo "   - Belge oluşturma, indirme ve yükleme işlevlerinin doğru çalışması"
  echo "   - Durum güncellemelerinin hem API hem de frontend üzerinde doğru yansıtılması"
}

# Main test fonksiyonu
run_all_tests() {
  echo -e "\nKDV İADESİ MODÜLÜ KAPSAMLI TEST PLANI"
  echo "========================================="
  
  # Test verileri oluştur
  generate_test_data
  
  # Her günün testlerini çalıştır
  test_day1
  test_day2
  test_day3
  test_day4
  
  # Entegrasyon testleri
  test_integration
  
  echo -e "\nTüm testler tamamlandı!"
}

# Test planı bilgisi
print_test_plan() {
  echo -e "\nKDV İADESİ MODÜLÜ TEST PLANI KULLANIMI"
  echo "======================================="
  echo "Bu script, KDV İadesi Modülünün farklı bileşenlerini test etmenizi sağlar."
  echo "Kullanım şekilleri:"
  echo "  ./kdv_iadesi_test_plani.sh all       : Tüm testleri çalıştırır"
  echo "  ./kdv_iadesi_test_plani.sh day1      : 1. gün testlerini çalıştırır"
  echo "  ./kdv_iadesi_test_plani.sh day2      : 2. gün testlerini çalıştırır"
  echo "  ./kdv_iadesi_test_plani.sh day3      : 3. gün testlerini çalıştırır"
  echo "  ./kdv_iadesi_test_plani.sh day4      : 4. gün testlerini çalıştırır"
  echo "  ./kdv_iadesi_test_plani.sh generate  : Sadece test verilerini oluşturur"
  echo "  ./kdv_iadesi_test_plani.sh integration: Entegrasyon test bilgilerini gösterir"
  echo "  ./kdv_iadesi_test_plani.sh help      : Bu yardım mesajını gösterir"
}

# Script parametrelerine göre doğru testi çalıştır
case "$1" in
  "all")
    run_all_tests
    ;;
  "day1")
    test_day1
    ;;
  "day2")
    test_day2
    ;;
  "day3")
    test_day3
    ;;
  "day4")
    test_day4
    ;;
  "generate")
    generate_test_data
    ;;
  "integration")
    test_integration
    ;;
  "help")
    print_test_plan
    ;;
  *)
    print_test_plan
    ;;
esac
