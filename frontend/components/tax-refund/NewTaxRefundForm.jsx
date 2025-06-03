import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { TaxRefundService } from '../../services/TaxRefundService';
import { CustomerService } from '../../services/CustomerService';
import { formatDate } from '../../utils/formatters';

const NewTaxRefundForm = ({ refundId = null }) => {
  const navigate = useNavigate();
  const [isEdit, setIsEdit] = useState(!!refundId);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState(null);
  const [customers, setCustomers] = useState([]);
  const [formData, setFormData] = useState({
    customer_id: '',
    tax_period_start: '',
    tax_period_end: '',
    reference_number: '',
    description: '',
  });

  useEffect(() => {
    const fetchCustomers = async () => {
      try {
        const data = await CustomerService.getCustomers();
        setCustomers(data);
      } catch (err) {
        console.error('Müşteriler yüklenirken hata oluştu:', err);
        setError('Müşteriler yüklenirken bir hata oluştu.');
      }
    };

    const fetchRefundData = async () => {
      if (refundId) {
        try {
          setLoading(true);
          const data = await TaxRefundService.getRefundRequestById(refundId);
          setFormData({
            customer_id: data.customer_id,
            tax_period_start: formatDate(data.tax_period_start, 'YYYY-MM-DD'),
            tax_period_end: formatDate(data.tax_period_end, 'YYYY-MM-DD'),
            reference_number: data.reference_number,
            description: data.description || '',
          });
        } catch (err) {
          console.error('KDV iadesi verisi yüklenirken hata oluştu:', err);
          setError('KDV iadesi verisi yüklenirken bir hata oluştu.');
        } finally {
          setLoading(false);
        }
      }
    };

    fetchCustomers();
    fetchRefundData();
  }, [refundId]);

  const handleChange = (e) => {
    const { name, value } = e.target;
    setFormData(prev => ({
      ...prev,
      [name]: value
    }));
  };

  const generateReferenceNumber = () => {
    const today = new Date();
    const dateStr = today.toISOString().slice(0, 10).replace(/-/g, '');
    const randomPart = Math.floor(Math.random() * 10000).toString().padStart(4, '0');
    return `KDV${dateStr}${randomPart}`;
  };

  const handleGenerateReference = () => {
    setFormData(prev => ({
      ...prev,
      reference_number: generateReferenceNumber()
    }));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    
    // Basit validasyon
    if (!formData.customer_id || !formData.tax_period_start || !formData.tax_period_end || !formData.reference_number) {
      setError('Lütfen tüm zorunlu alanları doldurun.');
      return;
    }

    try {
      setLoading(true);
      setError(null);
      
      if (isEdit) {
        await TaxRefundService.updateRefundRequest(refundId, formData);
        navigate(`/tax-refunds/${refundId}`);
      } else {
        const response = await TaxRefundService.createRefundRequest(formData);
        navigate(`/tax-refunds/${response.id}`);
      }
    } catch (err) {
      console.error('Form gönderilirken hata oluştu:', err);
      setError('KDV iadesi talebi oluşturulurken bir hata oluştu.');
    } finally {
      setLoading(false);
    }
  };

  if (loading && isEdit) return <div className="p-4 text-center">Yükleniyor...</div>;

  return (
    <div className="bg-white shadow rounded-lg p-6">
      <h2 className="text-xl font-semibold mb-6">
        {isEdit ? 'KDV İadesi Talebini Düzenle' : 'Yeni KDV İadesi Talebi Oluştur'}
      </h2>
      
      {error && (
        <div className="mb-4 p-3 bg-red-100 border border-red-400 text-red-700 rounded">
          {error}
        </div>
      )}
      
      <form onSubmit={handleSubmit}>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6 mb-6">
          <div>
            <label htmlFor="customer_id" className="block text-sm font-medium text-gray-700 mb-1">
              Müşteri <span className="text-red-500">*</span>
            </label>
            <select
              id="customer_id"
              name="customer_id"
              className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
              value={formData.customer_id}
              onChange={handleChange}
              required
            >
              <option value="">Müşteri Seçin</option>
              {customers.map(customer => (
                <option key={customer.id} value={customer.id}>
                  {customer.name} - {customer.tax_number}
                </option>
              ))}
            </select>
          </div>
          
          <div>
            <label htmlFor="reference_number" className="block text-sm font-medium text-gray-700 mb-1">
              Referans Numarası <span className="text-red-500">*</span>
            </label>
            <div className="flex">
              <input
                type="text"
                id="reference_number"
                name="reference_number"
                className="block w-full px-3 py-2 border border-gray-300 rounded-l-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
                value={formData.reference_number}
                onChange={handleChange}
                required
              />
              <button
                type="button"
                onClick={handleGenerateReference}
                className="px-4 py-2 bg-gray-200 text-gray-700 rounded-r-md hover:bg-gray-300"
              >
                Oluştur
              </button>
            </div>
          </div>
          
          <div>
            <label htmlFor="tax_period_start" className="block text-sm font-medium text-gray-700 mb-1">
              Dönem Başlangıç <span className="text-red-500">*</span>
            </label>
            <input
              type="date"
              id="tax_period_start"
              name="tax_period_start"
              className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
              value={formData.tax_period_start}
              onChange={handleChange}
              required
            />
          </div>
          
          <div>
            <label htmlFor="tax_period_end" className="block text-sm font-medium text-gray-700 mb-1">
              Dönem Bitiş <span className="text-red-500">*</span>
            </label>
            <input
              type="date"
              id="tax_period_end"
              name="tax_period_end"
              className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
              value={formData.tax_period_end}
              onChange={handleChange}
              required
            />
          </div>
        </div>
        
        <div className="mb-6">
          <label htmlFor="description" className="block text-sm font-medium text-gray-700 mb-1">
            Açıklama
          </label>
          <textarea
            id="description"
            name="description"
            rows="3"
            className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
            value={formData.description}
            onChange={handleChange}
          ></textarea>
        </div>
        
        <div className="flex justify-end space-x-3">
          <button
            type="button"
            onClick={() => navigate(-1)}
            className="px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            İptal
          </button>
          <button
            type="submit"
            disabled={loading}
            className="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            {loading ? 'İşleniyor...' : isEdit ? 'Güncelle' : 'Oluştur'}
          </button>
        </div>
      </form>
    </div>
  );
};

export default NewTaxRefundForm;
