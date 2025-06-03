import axios from 'axios';
import { API_BASE_URL } from '../config';

export const TaxRefundService = {
  // KDV iadesi taleplerini getir
  getRefundRequests: async (customerId, filters = {}) => {
    try {
      let url = `${API_BASE_URL}/tax-refunds/`;
      let params = { ...filters };
      
      if (customerId) {
        params.customer_id = customerId;
      }
      
      const response = await axios.get(url, { params });
      return response.data;
    } catch (error) {
      console.error('KDV iadesi talepleri alınırken hata:', error);
      throw error;
    }
  },
  
  // Belirli bir KDV iadesi talebini getir
  getRefundRequestById: async (id) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/tax-refunds/${id}`);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${id}) alınırken hata:`, error);
      throw error;
    }
  },
  
  // Yeni KDV iadesi talebi oluştur
  createRefundRequest: async (data) => {
    try {
      const response = await axios.post(`${API_BASE_URL}/tax-refunds/`, data);
      return response.data;
    } catch (error) {
      console.error('KDV iadesi talebi oluşturulurken hata:', error);
      throw error;
    }
  },
  
  // KDV iadesi talebini güncelle
  updateRefundRequest: async (id, data) => {
    try {
      const response = await axios.put(`${API_BASE_URL}/tax-refunds/${id}`, data);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${id}) güncellenirken hata:`, error);
      throw error;
    }
  },
  
  // KDV iadesi talebini sil
  deleteRefundRequest: async (id) => {
    try {
      const response = await axios.delete(`${API_BASE_URL}/tax-refunds/${id}`);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${id}) silinirken hata:`, error);
      throw error;
    }
  },
  
  // KDV iadesi durumunu güncelle
  updateRefundStatus: async (id, status) => {
    try {
      const response = await axios.post(`${API_BASE_URL}/tax-refunds/${id}/status`, { status });
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${id}) durumu güncellenirken hata:`, error);
      throw error;
    }
  },
  
  // Fatura doğrula
  verifyInvoice: async (refundId, invoiceId) => {
    try {
      const response = await axios.post(`${API_BASE_URL}/tax-refunds/${refundId}/verify-invoice/${invoiceId}`);
      return response.data;
    } catch (error) {
      console.error(`Fatura (ID: ${invoiceId}) doğrulanırken hata:`, error);
      throw error;
    }
  },
  
  // Belgeleri oluştur
  generateDocuments: async (id) => {
    try {
      const response = await axios.post(`${API_BASE_URL}/tax-refunds/${id}/generate-documents`);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${id}) belgeleri oluşturulurken hata:`, error);
      throw error;
    }
  },
  
  // KDV iadesi istatistiklerini getir
  getRefundStatistics: async (customerId) => {
    try {
      let url = `${API_BASE_URL}/tax-refunds/statistics`;
      let params = {};
      
      if (customerId) {
        params.customer_id = customerId;
      }
      
      const response = await axios.get(url, { params });
      return response.data;
    } catch (error) {
      console.error('KDV iadesi istatistikleri alınırken hata:', error);
      throw error;
    }
  }
};
