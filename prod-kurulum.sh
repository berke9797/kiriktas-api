#!/bin/bash
set -e

echo "🚀 Klasör yapısı hazırlanıyor..."
mkdir -p db templates frontend static utils

echo "📦 Gereksinimler yükleniyor..."
pip install --upgrade pip
pip install -r requirements.txt

echo "📄 .env dosyası ayarlanıyor..."
cat <<EOF > .env
SMTP_HOST=smtp.mailersend.net
SMTP_PORT=587
SMTP_USER=MS_xxx@example.mlsender.net
SMTP_PASS=your_password
MAIL_FROM=bkiriktas97@gmail.com
JWT_SECRET_KEY=supersecretkey
EOF

echo "🔧 Dockerfile oluşturuluyor..."
cat <<EOF > Dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY . .
RUN pip install --no-cache-dir --upgrade pip \\
 && pip install --no-cache-dir -r requirements.txt
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
EOF

echo "🌐 NGINX yapılandırması hazırlanıyor..."
mkdir -p nginx
cat <<EOF > nginx/nginx.conf
server {
    listen 80;
    location / {
        proxy_pass http://web:8000;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    }
}
EOF

echo "🐳 Docker Compose dosyası hazırlanıyor..."
cat <<EOF > docker-compose.yml
version: "3.8"

services:
  web:
    build: .
    container_name: kiriktas-api_web
    volumes:
      - .:/app
    expose:
      - "8000"
    env_file:
      - .env
    depends_on:
      - nginx

  nginx:
    image: nginx:latest
    container_name: kiriktas-api_nginx
    ports:
      - "8080:80"
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/conf.d/default.conf
    depends_on:
      - web
EOF

echo "🚀 Docker ile uygulama başlatılıyor..."
docker-compose down || true
docker-compose up -d --build

echo "✅ KırıktaşAPI prod hazır: http://localhost:8080"
