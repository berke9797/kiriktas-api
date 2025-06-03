import axios from 'axios';
import { API_BASE_URL } from '../config';

export const InvoiceService = {
  // Belirli bir KDV iadesi talebine ait faturaları getir
  getInvoicesByRefundRequest: async (refundId) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/tax-refunds/${refundId}/invoices`);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${refundId}) faturaları alınırken hata:`, error);
      throw error;
    }
  },
  
  // Tüm faturaları getir
  getInvoices: async (filters = {}) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/invoices`, { params: filters });
      return response.data;
    } catch (error) {
      console.error('Faturalar alınırken hata:', error);
      throw error;
    }
  },
  
  // Belirli bir faturayı getir
  getInvoiceById: async (id) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/invoices/${id}`);
      return response.data;
    } catch (error) {
      console.error(`Fatura (ID: ${id}) alınırken hata:`, error);
      throw error;
    }
  },
  
  // KDV iadesi talebine fatura ekle
  addInvoiceToRefundRequest: async (refundId, invoiceId, data = {}) => {
    try {
      const response = await axios.post(`${API_BASE_URL}/tax-refunds/${refundId}/invoices`, {
        invoice_id: invoiceId,
        ...data
      });
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${refundId}) fatura eklenirken hata:`, error);
      throw error;
    }
  },
  
  // Faturayı KDV iadesi talebinden kaldır
  removeInvoiceFromRefundRequest: async (refundId, invoiceId) => {
    try {
      const response = await axios.delete(`${API_BASE_URL}/tax-refunds/${refundId}/invoices/${invoiceId}`);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${refundId}) fatura kaldırılırken hata:`, error);
      throw error;
    }
  },
  
  // XML faturasını yükle ve analiz et
  uploadAndAnalyzeXML: async (file) => {
    try {
      const formData = new FormData();
      formData.append('file', file);
      
      const response = await axios.post(
        `${API_BASE_URL}/invoices/analyze-xml`, 
        formData,
        {
          headers: {
            'Content-Type': 'multipart/form-data'
          }
        }
      );
      
      return response.data;
    } catch (error) {
      console.error('XML faturası analiz edilirken hata:', error);
      throw error;
    }
  },
  
  // KDV iadesi için uygun faturaları getir
  getEligibleInvoicesForRefund: async (params = {}) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/invoices/eligible-for-refund`, { params });
      return response.data;
    } catch (error) {
      console.error('KDV iadesi için uygun faturalar alınırken hata:', error);
      throw error;
    }
  }
};
