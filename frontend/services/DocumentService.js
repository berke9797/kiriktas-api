import axios from 'axios';
import { API_BASE_URL } from '../config';

export const DocumentService = {
  // Belirli bir KDV iadesi talebine ait belgeleri getir
  getDocumentsByRefundRequest: async (refundId) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/tax-refunds/${refundId}/documents`);
      return response.data;
    } catch (error) {
      console.error(`KDV iadesi talebi (ID: ${refundId}) belgeleri alınırken hata:`, error);
      throw error;
    }
  },
  
  // Belirli bir belgeyi getir
  getDocumentById: async (id) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/documents/${id}`);
      return response.data;
    } catch (error) {
      console.error(`Belge (ID: ${id}) alınırken hata:`, error);
      throw error;
    }
  },
  
  // Belge yükle
  uploadDocument: async (refundId, file, documentType) => {
    try {
      const formData = new FormData();
      formData.append('file', file);
      formData.append('document_type', documentType);
      
      const response = await axios.post(
        `${API_BASE_URL}/tax-refunds/${refundId}/documents`, 
        formData,
        {
          headers: {
            'Content-Type': 'multipart/form-data'
          }
        }
      );
      
      return response.data;
    } catch (error) {
      console.error(`Belge yüklenirken hata:`, error);
      throw error;
    }
  },
  
  // Belge durumunu güncelle
  updateDocumentStatus: async (id, status) => {
    try {
      const response = await axios.put(`${API_BASE_URL}/documents/${id}/status`, { status });
      return response.data;
    } catch (error) {
      console.error(`Belge (ID: ${id}) durumu güncellenirken hata:`, error);
      throw error;
    }
  },
  
  // Belgeyi sil
  deleteDocument: async (id) => {
    try {
      const response = await axios.delete(`${API_BASE_URL}/documents/${id}`);
      return response.data;
    } catch (error) {
      console.error(`Belge (ID: ${id}) silinirken hata:`, error);
      throw error;
    }
  }
};
