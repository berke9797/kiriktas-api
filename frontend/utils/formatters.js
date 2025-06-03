// Tarih formatla
export const formatDate = (dateString, format = 'DD.MM.YYYY') => {
  if (!dateString) return '-';
  
  try {
    const date = new Date(dateString);
    
    if (isNaN(date.getTime())) {
      return '-';
    }
    
    if (format === 'YYYY-MM-DD') {
      return date.toISOString().split('T')[0];
    }
    
    // DD.MM.YYYY formatı için
    const day = date.getDate().toString().padStart(2, '0');
    const month = (date.getMonth() + 1).toString().padStart(2, '0');
    const year = date.getFullYear();
    
    return `${day}.${month}.${year}`;
  } catch (error) {
    console.error('Tarih formatlama hatası:', error);
    return '-';
  }
};

// Para birimi formatla
export const formatCurrency = (amount, currency = 'TRY') => {
  if (amount === undefined || amount === null) return '-';
  
  try {
    return new Intl.NumberFormat('tr-TR', {
      style: 'currency',
      currency: currency,
      minimumFractionDigits: 2
    }).format(amount);
  } catch (error) {
    console.error('Para birimi formatlama hatası:', error);
    return amount.toFixed(2) + ' ' + currency;
  }
};

// Vergi numarası formatla
export const formatTaxNumber = (taxNumber) => {
  if (!taxNumber) return '-';
  
  // 10 haneli vergi numarası ise XXX XXX XXXX formatına dönüştür
  if (taxNumber.length === 10) {
    return `${taxNumber.substring(0, 3)} ${taxNumber.substring(3, 6)} ${taxNumber.substring(6)}`;
  }
  
  return taxNumber;
};

// Telefon numarası formatla
export const formatPhoneNumber = (phoneNumber) => {
  if (!phoneNumber) return '-';
  
  // Türkiye formatı için (0XXX) XXX XX XX
  const cleaned = ('' + phoneNumber).replace(/\D/g, '');
  
  if (cleaned.length === 10) {
    return `(0${cleaned.substring(0, 3)}) ${cleaned.substring(3, 6)} ${cleaned.substring(6, 8)} ${cleaned.substring(8)}`;
  }
  
  return phoneNumber;
};

// Durum metni formatla
export const formatStatus = (status) => {
  const statusMap = {
    'draft': 'Taslak',
    'pending': 'Beklemede',
    'approved': 'Onaylandı',
    'rejected': 'Reddedildi',
    'completed': 'Tamamlandı',
    'active': 'Aktif',
    'inactive': 'Pasif'
  };
  
  return statusMap[status] || status;
};

// Dosya boyutu formatla
export const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 Bytes';
  
  const k = 1024;
  const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
};
