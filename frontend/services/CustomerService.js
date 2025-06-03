import axios from 'axios';
import { API_BASE_URL } from '../config';

export const CustomerService = {
  // Tüm müşterileri getir
  getCustomers: async (filters = {}) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/customers`, { params: filters });
      return response.data;
    } catch (error) {
      console.error('Müşteriler alınırken hata:', error);
      throw error;
    }
  },
  
  // Belirli bir müşteriyi getir
  getCustomerById: async (id) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/customers/${id}`);
      return response.data;
    } catch (error) {
      console.error(`Müşteri (ID: ${id}) alınırken hata:`, error);
      throw error;
    }
  },
  
  // Yeni müşteri oluştur
  createCustomer: async (data) => {
    try {
      const response = await axios.post(`${API_BASE_URL}/customers`, data);
      return response.data;
    } catch (error) {
      console.error('Müşteri oluşturulurken hata:', error);
      throw error;
    }
  },
  
  // Müşteriyi güncelle
  updateCustomer: async (id, data) => {
    try {
      const response = await axios.put(`${API_BASE_URL}/customers/${id}`, data);
      return response.data;
    } catch (error) {
      console.error(`Müşteri (ID: ${id}) güncellenirken hata:`, error);
      throw error;
    }
  },
  
  // Müşteriyi sil
  deleteCustomer: async (id) => {
    try {
      const response = await axios.delete(`${API_BASE_URL}/customers/${id}`);
      return response.data;
    } catch (error) {
      console.error(`Müşteri (ID: ${id}) silinirken hata:`, error);
      throw error;
    }
  },
  
  // Müşteri arama
  searchCustomers: async (query) => {
    try {
      const response = await axios.get(`${API_BASE_URL}/customers/search`, { params: { query } });
      return response.data;
    } catch (error) {
      console.error('Müşteri aranırken hata:', error);
      throw error;
    }
  }
};
