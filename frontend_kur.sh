#!/bin/bash

echo "🚀 Frontend kurulumu başlıyor..."

# 1. Projeyi oluştur
npm create vite@latest kiriktas-frontend -- --template react

# 2. Projeye gir
cd kiriktas-frontend

# 3. Bağımlılıkları yükle
npm install

# 4. Tailwind yükle
npm install -D tailwindcss postcss autoprefixer

# 5. Tailwind init
npx tailwindcss init -p

# 6. tailwind.config.js ayarla
sed -i 's/content: \[\]/content: \[".\/index.html", ".\/src\/*\*\/\*.{js,ts,jsx,tsx}"\]/' tailwind.config.js

# 7. src/index.css dosyasını oluştur
cat <<EOF > src/index.css
@tailwind base;
@tailwind components;
@tailwind utilities;
EOF

# 8. src/App.jsx içine örnek bir bileşen yaz
cat <<EOF > src/App.jsx
function App() {
  return (
    <div className="min-h-screen flex items-center justify-center bg-gray-100 text-center">
      <div className="bg-white p-8 rounded-xl shadow-xl">
        <h1 className="text-2xl font-bold text-gray-800">Kiriktas Frontend Başladı 💻</h1>
        <p className="mt-4 text-gray-500">Şimdi backend'e bağlanmaya hazır!</p>
      </div>
    </div>
  );
}
export default App;
EOF

echo "✅ Kurulum tamamlandı. Şimdi başlatmak için:"

echo ""
echo "cd kiriktas-frontend"
echo "npm run dev"
