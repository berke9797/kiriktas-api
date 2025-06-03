#!/bin/bash

# KDV İadesi Modülü - Gün 4: Frontend Bileşenleri Kurulum Scripti
# Bu script, KDV İadesi Modülünün 4. gün frontend geliştirmelerini içerir

echo "KDV İadesi Modülü - Gün 4: Frontend Bileşenleri Kurulumu başlatılıyor..."
echo "-----------------------------------------------------------------------"

# Gerekli frontend klasörlerini oluştur
echo "Frontend klasör yapısı oluşturuluyor..."
mkdir -p frontend/components/tax-refund
mkdir -p frontend/pages/tax-refund
mkdir -p frontend/services
mkdir -p frontend/utils

# ---------- GÜN 4: Frontend Bileşenleri ----------

# React Bileşenleri
echo "React bileşenleri oluşturuluyor..."

# TaxRefundList bileşeni
cat > frontend/components/tax-refund/TaxRefundList.jsx << 'EOL'
import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import { TaxRefundService } from '../../services/TaxRefundService';
import { formatDate, formatCurrency } from '../../utils/formatters';

const TaxRefundList = ({ customerId }) => {
  const [refunds, setRefunds] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [filters, setFilters] = useState({
    status: 'all',
    period: 'all',
  });

  useEffect(() => {
    const fetchRefunds = async () => {
      try {
        setLoading(true);
        const data = await TaxRefundService.getRefundRequests(customerId, filters);
        setRefunds(data);
        setError(null);
      } catch (err) {
        setError('KDV iadesi talepleri yüklenirken bir hata oluştu.');
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    fetchRefunds();
  }, [customerId, filters]);

  const handleFilterChange = (e) => {
    const { name, value } = e.target;
    setFilters(prev => ({
      ...prev,
      [name]: value
    }));
  };

  const getStatusBadgeClass = (status) => {
    switch (status) {
      case 'draft': return 'bg-gray-200 text-gray-800';
      case 'pending': return 'bg-yellow-200 text-yellow-800';
      case 'approved': return 'bg-green-200 text-green-800';
      case 'rejected': return 'bg-red-200 text-red-800';
      case 'completed': return 'bg-blue-200 text-blue-800';
      default: return 'bg-gray-200 text-gray-800';
    }
  };

  const getStatusText = (status) => {
    switch (status) {
      case 'draft': return 'Taslak';
      case 'pending': return 'Beklemede';
      case 'approved': return 'Onaylandı';
      case 'rejected': return 'Reddedildi';
      case 'completed': return 'Tamamlandı';
      default: return status;
    }
  };

  if (loading) return <div className="p-4 text-center">Yükleniyor...</div>;
  if (error) return <div className="p-4 text-center text-red-500">{error}</div>;

  return (
    <div className="bg-white shadow rounded-lg p-4">
      <div className="flex justify-between items-center mb-4">
        <h2 className="text-xl font-semibold">KDV İadesi Talepleri</h2>
        <Link 
          to="/tax-refunds/new" 
          className="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700"
        >
          Yeni Talep Oluştur
        </Link>
      </div>

      <div className="mb-4 flex flex-wrap gap-3">
        <div>
          <label htmlFor="status" className="block text-sm font-medium text-gray-700">Durum</label>
          <select
            id="status"
            name="status"
            className="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm rounded-md"
            value={filters.status}
            onChange={handleFilterChange}
          >
            <option value="all">Tümü</option>
            <option value="draft">Taslak</option>
            <option value="pending">Beklemede</option>
            <option value="approved">Onaylandı</option>
            <option value="rejected">Reddedildi</option>
            <option value="completed">Tamamlandı</option>
          </select>
        </div>
        <div>
          <label htmlFor="period" className="block text-sm font-medium text-gray-700">Dönem</label>
          <select
            id="period"
            name="period"
            className="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm rounded-md"
            value={filters.period}
            onChange={handleFilterChange}
          >
            <option value="all">Tüm Dönemler</option>
            <option value="2024-01">Ocak 2024</option>
            <option value="2024-02">Şubat 2024</option>
            <option value="2024-03">Mart 2024</option>
            {/* Daha fazla dönem eklenebilir */}
          </select>
        </div>
      </div>

      {refunds.length === 0 ? (
        <div className="text-center py-8 text-gray-500">
          Herhangi bir KDV iadesi talebi bulunamadı.
        </div>
      ) : (
        <div className="overflow-x-auto">
          <table className="min-w-full divide-y divide-gray-200">
            <thead className="bg-gray-50">
              <tr>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Referans No
                </th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Dönem
                </th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Tutar
                </th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Durum
                </th>
                <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Oluşturma Tarihi
                </th>
                <th scope="col" className="relative px-6 py-3">
                  <span className="sr-only">İşlemler</span>
                </th>
              </tr>
            </thead>
            <tbody className="bg-white divide-y divide-gray-200">
              {refunds.map((refund) => (
                <tr key={refund.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                    {refund.reference_number}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    {formatDate(refund.tax_period_start)} - {formatDate(refund.tax_period_end)}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    {formatCurrency(refund.total_refund_amount)}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap">
                    <span className={`px-2 inline-flex text-xs leading-5 font-semibold rounded-full ${getStatusBadgeClass(refund.status)}`}>
                      {getStatusText(refund.status)}
                    </span>
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    {formatDate(refund.created_at)}
                  </td>
                  <td className="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                    <Link to={`/tax-refunds/${refund.id}`} className="text-blue-600 hover:text-blue-900 mr-4">
                      Görüntüle
                    </Link>
                    {refund.status === 'draft' && (
                      <Link to={`/tax-refunds/${refund.id}/edit`} className="text-green-600 hover:text-green-900">
                        Düzenle
                      </Link>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
};

export default TaxRefundList;
EOL

# TaxRefundDetail bileşeni
cat > frontend/components/tax-refund/TaxRefundDetail.jsx << 'EOL'
import React, { useState, useEffect } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { TaxRefundService } from '../../services/TaxRefundService';
import { DocumentService } from '../../services/DocumentService';
import { InvoiceService } from '../../services/InvoiceService';
import { formatDate, formatCurrency } from '../../utils/formatters';
import Timeline from '../common/Timeline';
import ConfirmModal from '../common/ConfirmModal';
import FileUploadModal from '../common/FileUploadModal';

const TaxRefundDetail = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const [refund, setRefund] = useState(null);
  const [invoices, setInvoices] = useState([]);
  const [documents, setDocuments] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [showConfirmModal, setShowConfirmModal] = useState(false);
  const [showUploadModal, setShowUploadModal] = useState(false);
  const [actionType, setActionType] = useState(null);

  useEffect(() => {
    const fetchRefundDetails = async () => {
      try {
        setLoading(true);
        const refundData = await TaxRefundService.getRefundRequestById(id);
        setRefund(refundData);
        
        const invoicesData = await InvoiceService.getInvoicesByRefundRequest(id);
        setInvoices(invoicesData);
        
        const documentsData = await DocumentService.getDocumentsByRefundRequest(id);
        setDocuments(documentsData);
        
        setError(null);
      } catch (err) {
        setError('KDV iadesi detayları yüklenirken bir hata oluştu.');
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    fetchRefundDetails();
  }, [id]);

  const handleStatusChange = async (newStatus) => {
    setActionType(newStatus);
    setShowConfirmModal(true);
  };

  const confirmStatusChange = async () => {
    try {
      setLoading(true);
      await TaxRefundService.updateRefundStatus(id, actionType);
      const updatedRefund = await TaxRefundService.getRefundRequestById(id);
      setRefund(updatedRefund);
      setShowConfirmModal(false);
    } catch (err) {
      setError('Durum güncellenirken bir hata oluştu.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  const handleGenerateDocuments = async () => {
    try {
      setLoading(true);
      await TaxRefundService.generateDocuments(id);
      const documentsData = await DocumentService.getDocumentsByRefundRequest(id);
      setDocuments(documentsData);
    } catch (err) {
      setError('Belgeler oluşturulurken bir hata oluştu.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  const handleUploadDocument = () => {
    setShowUploadModal(true);
  };

  const confirmUpload = async (file, documentType) => {
    try {
      setLoading(true);
      await DocumentService.uploadDocument(id, file, documentType);
      const documentsData = await DocumentService.getDocumentsByRefundRequest(id);
      setDocuments(documentsData);
      setShowUploadModal(false);
    } catch (err) {
      setError('Belge yüklenirken bir hata oluştu.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  const handleVerifyInvoice = async (invoiceId) => {
    try {
      setLoading(true);
      await TaxRefundService.verifyInvoice(id, invoiceId);
      const invoicesData = await InvoiceService.getInvoicesByRefundRequest(id);
      setInvoices(invoicesData);
    } catch (err) {
      setError('Fatura doğrulanırken bir hata oluştu.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  const getStatusBadgeClass = (status) => {
    switch (status) {
      case 'draft': return 'bg-gray-200 text-gray-800';
      case 'pending': return 'bg-yellow-200 text-yellow-800';
      case 'approved': return 'bg-green-200 text-green-800';
      case 'rejected': return 'bg-red-200 text-red-800';
      case 'completed': return 'bg-blue-200 text-blue-800';
      default: return 'bg-gray-200 text-gray-800';
    }
  };

  const getStatusText = (status) => {
    switch (status) {
      case 'draft': return 'Taslak';
      case 'pending': return 'Beklemede';
      case 'approved': return 'Onaylandı';
      case 'rejected': return 'Reddedildi';
      case 'completed': return 'Tamamlandı';
      default: return status;
    }
  };

  if (loading && !refund) return <div className="p-4 text-center">Yükleniyor...</div>;
  if (error) return <div className="p-4 text-center text-red-500">{error}</div>;
  if (!refund) return <div className="p-4 text-center">KDV iadesi talebi bulunamadı.</div>;

  return (
    <div className="bg-white shadow rounded-lg p-4">
      <div className="flex justify-between items-center mb-6">
        <h2 className="text-2xl font-semibold">KDV İadesi Talebi Detayı</h2>
        <div className="flex space-x-2">
          {refund.status === 'draft' && (
            <>
              <button
                onClick={() => navigate(`/tax-refunds/${id}/edit`)}
                className="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700"
              >
                Düzenle
              </button>
              <button
                onClick={() => handleStatusChange('pending')}
                className="px-4 py-2 bg-green-600 text-white rounded hover:bg-green-700"
              >
                Gönder
              </button>
            </>
          )}
          {refund.status === 'pending' && (
            <button
              onClick={() => handleStatusChange('draft')}
              className="px-4 py-2 bg-gray-600 text-white rounded hover:bg-gray-700"
            >
              Taslağa Çevir
            </button>
          )}
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6 mb-6">
        <div className="bg-gray-50 p-4 rounded">
          <h3 className="text-lg font-medium mb-3">Genel Bilgiler</h3>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <p className="text-sm text-gray-500">Referans Numarası</p>
              <p className="font-medium">{refund.reference_number}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Durum</p>
              <span className={`px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full ${getStatusBadgeClass(refund.status)}`}>
                {getStatusText(refund.status)}
              </span>
            </div>
            <div>
              <p className="text-sm text-gray-500">Dönem Başlangıç</p>
              <p className="font-medium">{formatDate(refund.tax_period_start)}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Dönem Bitiş</p>
              <p className="font-medium">{formatDate(refund.tax_period_end)}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Toplam İade Tutarı</p>
              <p className="font-medium">{formatCurrency(refund.total_refund_amount)}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Oluşturma Tarihi</p>
              <p className="font-medium">{formatDate(refund.created_at)}</p>
            </div>
          </div>
        </div>

        <div className="bg-gray-50 p-4 rounded">
          <h3 className="text-lg font-medium mb-3">Müşteri Bilgileri</h3>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <p className="text-sm text-gray-500">Müşteri Adı</p>
              <p className="font-medium">{refund.customer?.name || '-'}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Vergi Numarası</p>
              <p className="font-medium">{refund.customer?.tax_number || '-'}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Vergi Dairesi</p>
              <p className="font-medium">{refund.customer?.tax_office || '-'}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Telefon</p>
              <p className="font-medium">{refund.customer?.phone || '-'}</p>
            </div>
          </div>
        </div>
      </div>

      <div className="mb-8">
        <div className="flex justify-between items-center mb-3">
          <h3 className="text-lg font-medium">Faturalar</h3>
          {refund.status === 'draft' && (
            <button
              onClick={() => navigate(`/tax-refunds/${id}/add-invoices`)}
              className="px-3 py-1 bg-blue-600 text-white text-sm rounded hover:bg-blue-700"
            >
              Fatura Ekle
            </button>
          )}
        </div>
        
        {invoices.length === 0 ? (
          <div className="text-center py-4 bg-gray-50 rounded">
            <p className="text-gray-500">Henüz fatura eklenmemiş.</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="min-w-full divide-y divide-gray-200">
              <thead className="bg-gray-50">
                <tr>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Fatura No
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Tarih
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Tedarikçi
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    KDV Tutarı
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    İade Tutarı
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Durum
                  </th>
                  <th scope="col" className="relative px-6 py-3">
                    <span className="sr-only">İşlemler</span>
                  </th>
                </tr>
              </thead>
              <tbody className="bg-white divide-y divide-gray-200">
                {invoices.map((invoice) => (
                  <tr key={invoice.id}>
                    <td className="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                      {invoice.invoice_number}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      {formatDate(invoice.invoice_date)}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      {invoice.supplier_name}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      {formatCurrency(invoice.tax_amount)}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      {formatCurrency(invoice.refund_amount)}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap">
                      {invoice.is_verified ? (
                        <span className="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-200 text-green-800">
                          Doğrulandı
                        </span>
                      ) : (
                        <span className="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-yellow-200 text-yellow-800">
                          Doğrulanmadı
                        </span>
                      )}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      {!invoice.is_verified && refund.status === 'draft' && (
                        <button
                          onClick={() => handleVerifyInvoice(invoice.id)}
                          className="text-blue-600 hover:text-blue-900"
                        >
                          Doğrula
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <div className="mb-8">
        <div className="flex justify-between items-center mb-3">
          <h3 className="text-lg font-medium">Belgeler</h3>
          <div className="flex space-x-2">
            {refund.status === 'draft' && (
              <>
                <button
                  onClick={handleUploadDocument}
                  className="px-3 py-1 bg-blue-600 text-white text-sm rounded hover:bg-blue-700"
                >
                  Belge Yükle
                </button>
                <button
                  onClick={handleGenerateDocuments}
                  className="px-3 py-1 bg-green-600 text-white text-sm rounded hover:bg-green-700"
                >
                  Belgeleri Oluştur
                </button>
              </>
            )}
          </div>
        </div>
        
        {documents.length === 0 ? (
          <div className="text-center py-4 bg-gray-50 rounded">
            <p className="text-gray-500">Henüz belge eklenmemiş.</p>
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {documents.map((doc) => (
              <div key={doc.id} className="border rounded-lg p-4 hover:bg-gray-50">
                <div className="flex justify-between items-start">
                  <div>
                    <h4 className="font-medium">{doc.document_type}</h4>
                    <p className="text-sm text-gray-500">
                      {formatDate(doc.created_at)}
                    </p>
                  </div>
                  <span className={`px-2 inline-flex text-xs leading-5 font-semibold rounded-full ${
                    doc.status === 'active' ? 'bg-green-200 text-green-800' : 'bg-gray-200 text-gray-800'
                  }`}>
                    {doc.status === 'active' ? 'Aktif' : 'Pasif'}
                  </span>
                </div>
                <div className="mt-3 flex space-x-2">
                  <a
                    href={doc.file_url}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="px-2 py-1 text-xs bg-blue-600 text-white rounded hover:bg-blue-700"
                  >
                    Görüntüle
                  </a>
                  <a
                    href={doc.file_url}
                    download
                    className="px-2 py-1 text-xs bg-gray-600 text-white rounded hover:bg-gray-700"
                  >
                    İndir
                  </a>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      <div className="mb-8">
        <h3 className="text-lg font-medium mb-3">Süreç Takibi</h3>
        {refund.steps && refund.steps.length > 0 ? (
          <Timeline steps={refund.steps} />
        ) : (
          <div className="text-center py-4 bg-gray-50 rounded">
            <p className="text-gray-500">Süreç bilgisi bulunamadı.</p>
          </div>
        )}
      </div>

      <ConfirmModal
        isOpen={showConfirmModal}
        title="Durumu Değiştir"
        message={`KDV iadesi talebinin durumunu '${getStatusText(actionType)}' olarak değiştirmek istediğinizden emin misiniz?`}
        confirmText="Evet, Değiştir"
        cancelText="İptal"
        onConfirm={confirmStatusChange}
        onCancel={() => setShowConfirmModal(false)}
      />

      <FileUploadModal
        isOpen={showUploadModal}
        title="Belge Yükle"
        documentTypes={[
          { id: 'kdv_form', name: 'KDV İadesi Formu' },
          { id: 'invoice_list', name: 'Fatura Listesi' },
          { id: 'tax_declaration', name: 'Vergi Beyannamesi' },
          { id: 'other', name: 'Diğer' },
        ]}
        onConfirm={confirmUpload}
        onCancel={() => setShowUploadModal(false)}
      />
    </div>
  );
};

export default TaxRefundDetail;
EOL

# NewTaxRefundForm bileşeni
cat > frontend/components/tax-refund/NewTaxRefundForm.jsx << 'EOL'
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
EOL

# TaxRefundDashboard bileşeni
cat > frontend/components/tax-refund/TaxRefundDashboard.jsx << 'EOL'
import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import { TaxRefundService } from '../../services/TaxRefundService';
import { formatCurrency } from '../../utils/formatters';

const TaxRefundDashboard = ({ customerId }) => {
  const [stats, setStats] = useState(null);
  const [recentRefunds, setRecentRefunds] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  useEffect(() => {
    const fetchDashboardData = async () => {
      try {
        setLoading(true);
        
        // İstatistikleri getir
        const statsData = await TaxRefundService.getRefundStatistics(customerId);
        setStats(statsData);
        
        // Son talepleri getir
        const filters = { limit: 5, sort: 'created_at:desc' };
        const refundsData = await TaxRefundService.getRefundRequests(customerId, filters);
        setRecentRefunds(refundsData);
        
        setError(null);
      } catch (err) {
        setError('Dashboard verileri yüklenirken bir hata oluştu.');
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    fetchDashboardData();
  }, [customerId]);

  const getStatusBadgeClass = (status) => {
    switch (status) {
      case 'draft': return 'bg-gray-200 text-gray-800';
      case 'pending': return 'bg-yellow-200 text-yellow-800';
      case 'approved': return 'bg-green-200 text-green-800';
      case 'rejected': return 'bg-red-200 text-red-800';
      case 'completed': return 'bg-blue-200 text-blue-800';
      default: return 'bg-gray-200 text-gray-800';
    }
  };

  const getStatusText = (status) => {
    switch (status) {
      case 'draft': return 'Taslak';
      case 'pending': return 'Beklemede';
      case 'approved': return 'Onaylandı';
      case 'rejected': return 'Reddedildi';
      case 'completed': return 'Tamamlandı';
      default: return status;
    }
  };

  if (loading) return <div className="p-4 text-center">Yükleniyor...</div>;
  if (error) return <div className="p-4 text-center text-red-500">{error}</div>;

  return (
    <div className="space-y-6">
      {/* İstatistik Kartları */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-white shadow rounded-lg p-4">
          <h3 className="text-sm font-medium text-gray-500">Toplam KDV İadesi</h3>
          <p className="mt-1 text-2xl font-semibold text-blue-600">
            {formatCurrency(stats?.total_refund_amount || 0)}
          </p>
        </div>
        
        <div className="bg-white shadow rounded-lg p-4">
          <h3 className="text-sm font-medium text-gray-500">Tamamlanan İadeler</h3>
          <p className="mt-1 text-2xl font-semibold text-green-600">
            {formatCurrency(stats?.completed_refund_amount || 0)}
          </p>
          <p className="mt-1 text-sm text-gray-500">
            {stats?.completed_refund_count || 0} adet talep
          </p>
        </div>
        
        <div className="bg-white shadow rounded-lg p-4">
          <h3 className="text-sm font-medium text-gray-500">Bekleyen İadeler</h3>
          <p className="mt-1 text-2xl font-semibold text-yellow-600">
            {formatCurrency(stats?.pending_refund_amount || 0)}
          </p>
          <p className="mt-1 text-sm text-gray-500">
            {stats?.pending_refund_count || 0} adet talep
          </p>
        </div>
        
        <div className="bg-white shadow rounded-lg p-4">
          <h3 className="text-sm font-medium text-gray-500">Reddedilen İadeler</h3>
          <p className="mt-1 text-2xl font-semibold text-red-600">
            {formatCurrency(stats?.rejected_refund_amount || 0)}
          </p>
          <p className="mt-1 text-sm text-gray-500">
            {stats?.rejected_refund_count || 0} adet talep
          </p>
        </div>
      </div>
      
      {/* Son KDV İadesi Talepleri */}
      <div className="bg-white shadow rounded-lg p-4">
        <div className="flex justify-between items-center mb-4">
          <h2 className="text-lg font-semibold">Son KDV İadesi Talepleri</h2>
          <Link 
            to="/tax-refunds" 
            className="text-blue-600 hover:text-blue-800 text-sm font-medium"
          >
            Tümünü Görüntüle
          </Link>
        </div>
        
        {recentRefunds.length === 0 ? (
          <div className="text-center py-4 text-gray-500">
            Henüz KDV iadesi talebi bulunmamaktadır.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="min-w-full divide-y divide-gray-200">
              <thead className="bg-gray-50">
                <tr>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Referans No
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Dönem
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Tutar
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Durum
                  </th>
                  <th scope="col" className="relative px-6 py-3">
                    <span className="sr-only">İşlemler</span>
                  </th>
                </tr>
              </thead>
              <tbody className="bg-white divide-y divide-gray-200">
                {recentRefunds.map((refund) => (
                  <tr key={refund.id} className="hover:bg-gray-50">
                    <td className="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                      {refund.reference_number}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      {new Date(refund.tax_period_start).toLocaleDateString()} - {new Date(refund.tax_period_end).toLocaleDateString()}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      {formatCurrency(refund.total_refund_amount)}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap">
                      <span className={`px-2 inline-flex text-xs leading-5 font-semibold rounded-full ${getStatusBadgeClass(refund.status)}`}>
                        {getStatusText(refund.status)}
                      </span>
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <Link to={`/tax-refunds/${refund.id}`} className="text-blue-600 hover:text-blue-900">
                        Görüntüle
                      </Link>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
      
      {/* Hızlı İşlemler */}
      <div className="bg-white shadow rounded-lg p-4">
        <h2 className="text-lg font-semibold mb-4">Hızlı İşlemler</h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <Link
            to="/tax-refunds/new"
            className="flex items-center space-x-3 p-3 bg-blue-50 rounded-lg hover:bg-blue-100"
          >
            <div className="w-10 h-10 rounded-full bg-blue-500 flex items-center justify-center">
              <svg xmlns="http://www.w3.org/2000/svg" className="h-6 w-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
              </svg>
            </div>
            <span className="font-medium">Yeni KDV İadesi Talebi</span>
          </Link>
          
          <Link
            to="/invoices"
            className="flex items-center space-x-3 p-3 bg-green-50 rounded-lg hover:bg-green-100"
          >
            <div className="w-10 h-10 rounded-full bg-green-500 flex items-center justify-center">
              <svg xmlns="http://www.w3.org/2000/svg" className="h-6 w-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
              </svg>
            </div>
            <span className="font-medium">Faturaları Görüntüle</span>
          </Link>
          
          <Link
            to="/reports"
            className="flex items-center space-x-3 p-3 bg-purple-50 rounded-lg hover:bg-purple-100"
          >
            <div className="w-10 h-10 rounded-full bg-purple-500 flex items-center justify-center">
              <svg xmlns="http://www.w3.org/2000/svg" className="h-6 w-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z" />
              </svg>
            </div>
            <span className="font-medium">Raporları Görüntüle</span>
          </Link>
        </div>
      </div>
    </div>
  );
};

export default TaxRefundDashboard;
EOL

# Yardımcı Bileşenler Oluştur
echo "Yardımcı bileşenler oluşturuluyor..."

# ConfirmModal bileşeni
mkdir -p frontend/components/common
cat > frontend/components/common/ConfirmModal.jsx << 'EOL'
import React from 'react';

const ConfirmModal = ({ 
  isOpen, 
  title, 
  message, 
  confirmText = 'Onayla', 
  cancelText = 'İptal',
  onConfirm, 
  onCancel 
}) => {
  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 bg-black bg-opacity-30 flex items-center justify-center z-50">
      <div className="bg-white rounded-lg shadow-lg w-full max-w-md p-6 animate-fade-in">
        <h3 className="text-lg font-semibold mb-2">{title}</h3>
        <p className="text-gray-600 mb-6">{message}</p>
        <div className="flex justify-end space-x-3">
          <button
            type="button"
            onClick={onCancel}
            className="px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            {cancelText}
          </button>
          <button
            type="button"
            onClick={onConfirm}
            className="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            {confirmText}
          </button>
        </div>
      </div>
    </div>
  );
};

export default ConfirmModal;
EOL

# FileUploadModal bileşeni
cat > frontend/components/common/FileUploadModal.jsx << 'EOL'
import React, { useState } from 'react';

const FileUploadModal = ({ 
  isOpen, 
  title, 
  documentTypes = [],
  onConfirm, 
  onCancel 
}) => {
  const [file, setFile] = useState(null);
  const [documentType, setDocumentType] = useState('');
  const [error, setError] = useState(null);

  if (!isOpen) return null;

  const handleFileChange = (e) => {
    const selectedFile = e.target.files[0];
    setFile(selectedFile);
    setError(null);
  };

  const handleSubmit = () => {
    if (!file) {
      setError('Lütfen bir dosya seçin.');
      return;
    }

    if (!documentType) {
      setError('Lütfen belge türü seçin.');
      return;
    }

    onConfirm(file, documentType);
    resetForm();
  };

  const resetForm = () => {
    setFile(null);
    setDocumentType('');
    setError(null);
  };

  const handleCancel = () => {
    resetForm();
    onCancel();
  };

  return (
    <div className="fixed inset-0 bg-black bg-opacity-30 flex items-center justify-center z-50">
      <div className="bg-white rounded-lg shadow-lg w-full max-w-md p-6 animate-fade-in">
        <h3 className="text-lg font-semibold mb-4">{title}</h3>
        
        {error && (
          <div className="mb-4 p-3 bg-red-100 border border-red-400 text-red-700 rounded">
            {error}
          </div>
        )}
        
        <div className="mb-4">
          <label htmlFor="document-type" className="block text-sm font-medium text-gray-700 mb-1">
            Belge Türü
          </label>
          <select
            id="document-type"
            value={documentType}
            onChange={(e) => setDocumentType(e.target.value)}
            className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
          >
            <option value="">Belge türü seçin</option>
            {documentTypes.map((type) => (
              <option key={type.id} value={type.id}>{type.name}</option>
            ))}
          </select>
        </div>
        
        <div className="mb-6">
          <label htmlFor="file-upload" className="block text-sm font-medium text-gray-700 mb-1">
            Dosya Seçin
          </label>
          <input
            id="file-upload"
            name="file-upload"
            type="file"
            onChange={handleFileChange}
            className="block w-full text-sm text-gray-500 file:mr-4 file:py-2 file:px-4 file:rounded-md file:border-0 file:text-sm file:font-semibold file:bg-blue-50 file:text-blue-700 hover:file:bg-blue-100"
          />
          {file && (
            <p className="mt-2 text-sm text-gray-500">
              Seçilen dosya: {file.name} ({(file.size / 1024).toFixed(2)} KB)
            </p>
          )}
        </div>
        
        <div className="flex justify-end space-x-3">
          <button
            type="button"
            onClick={handleCancel}
            className="px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            İptal
          </button>
          <button
            type="button"
            onClick={handleSubmit}
            className="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            Yükle
          </button>
        </div>
      </div>
    </div>
  );
};

export default FileUploadModal;
EOL

# Timeline bileşeni
cat > frontend/components/common/Timeline.jsx << 'EOL'
import React from 'react';
import { formatDate } from '../../utils/formatters';

const Timeline = ({ steps }) => {
  if (!steps || steps.length === 0) {
    return (
      <div className="text-center py-4">
        <p className="text-gray-500">Henüz adım bulunmamaktadır.</p>
      </div>
    );
  }

  const getStepIconClass = (status) => {
    switch (status) {
      case 'completed':
        return 'bg-green-500';
      case 'current':
        return 'bg-blue-500';
      case 'pending':
        return 'bg-gray-300';
      case 'error':
        return 'bg-red-500';
      default:
        return 'bg-gray-300';
    }
  };

  return (
    <div className="flow-root">
      <ul className="-mb-8">
        {steps.map((step, stepIdx) => (
          <li key={step.id || stepIdx}>
            <div className="relative pb-8">
              {stepIdx !== steps.length - 1 ? (
                <span
                  className="absolute top-4 left-4 -ml-px h-full w-0.5 bg-gray-200"
                  aria-hidden="true"
                />
              ) : null}
              <div className="relative flex space-x-3">
                <div>
                  <span
                    className={`h-8 w-8 rounded-full flex items-center justify-center ring-8 ring-white ${getStepIconClass(step.status)}`}
                  >
                    {step.status === 'completed' ? (
                      <svg className="h-5 w-5 text-white" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor">
                        <path fillRule="evenodd" d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z" clipRule="evenodd" />
                      </svg>
                    ) : step.status === 'current' ? (
                      <svg className="h-5 w-5 text-white" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor">
                        <path fillRule="evenodd" d="M10 3a1 1 0 00-1 1v5H4a1 1 0 100 2h5v5a1 1 0 102 0v-5h5a1 1 0 100-2h-5V4a1 1 0 00-1-1z" clipRule="evenodd" />
#!/bin/bash

# KDV İadesi Modülü - Gün 4: Frontend Bileşenleri Kurulum Scripti (Devam)
# Bu script, KDV İadesi Modülünün 4. gün frontend geliştirmelerinin devamını içerir

echo "KDV İadesi Modülü - Gün 4: Frontend Bileşenleri Kurulumu (Devam)"
echo "-----------------------------------------------------------------------"

# Timeline bileşeni - kaldığımız yerden devam
cat >> frontend/components/common/Timeline.jsx << 'EOL'
                      </svg>
                    ) : step.status === 'error' ? (
                      <svg className="h-5 w-5 text-white" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor">
                        <path fillRule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z" clipRule="evenodd" />
                      </svg>
                    ) : (
                      <svg className="h-5 w-5 text-gray-500" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor">
                        <path fillRule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z" clipRule="evenodd" />
                      </svg>
                    )}
                  </span>
                </div>
                <div className="min-w-0 flex-1 pt-1.5">
                  <div>
                    <p className="text-sm font-medium text-gray-900">{step.title}</p>
                    <p className="mt-1 text-sm text-gray-500">{step.description}</p>
                  </div>
                  <div className="mt-2 text-sm text-gray-500">
                    <p>{formatDate(step.created_at)}</p>
                    {step.user_name && (
                      <p className="text-xs text-gray-400 mt-1">
                        {step.user_name} tarafından
                      </p>
                    )}
                  </div>
                </div>
              </div>
            </div>
          </li>
        ))}
      </ul>
    </div>
  );
};

export default Timeline;
EOL

# Servis Dosyaları Oluştur
echo "Servis dosyaları oluşturuluyor..."

# TaxRefundService
cat > frontend/services/TaxRefundService.js << 'EOL'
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
EOL

# DocumentService
cat > frontend/services/DocumentService.js << 'EOL'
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
EOL

# CustomerService
cat > frontend/services/CustomerService.js << 'EOL'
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
EOL

# InvoiceService
cat > frontend/services/InvoiceService.js << 'EOL'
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
EOL

# Utils klasörü ve yardımcı fonksiyonlar
mkdir -p frontend/utils
cat > frontend/utils/formatters.js << 'EOL'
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
EOL

# Rota Tanımlamaları
cat > frontend/routes.jsx << 'EOL'
import React from 'react';
import { Routes, Route, Navigate } from 'react-router-dom';

// Layout
import MainLayout from './layouts/MainLayout';

// KDV İadesi Sayfaları
import TaxRefundListPage from './pages/tax-refund/TaxRefundListPage';
import TaxRefundDetailPage from './pages/tax-refund/TaxRefundDetailPage';
import NewTaxRefundPage from './pages/tax-refund/NewTaxRefundPage';
import EditTaxRefundPage from './pages/tax-refund/EditTaxRefundPage';
import TaxRefundDashboardPage from './pages/tax-refund/TaxRefundDashboardPage';
import AddInvoicesToRefundPage from './pages/tax-refund/AddInvoicesToRefundPage';

// Diğer Sayfalar
import DashboardPage from './pages/DashboardPage';
import NotFoundPage from './pages/NotFoundPage';

const AppRoutes = () => {
  return (
    <Routes>
      <Route path="/" element={<MainLayout />}>
        {/* Ana Sayfa */}
        <Route index element={<Navigate to="/dashboard" replace />} />
        <Route path="dashboard" element={<DashboardPage />} />
        
        {/* KDV İadesi Sayfaları */}
        <Route path="tax-refunds">
          <Route index element={<TaxRefundListPage />} />
          <Route path=":id" element={<TaxRefundDetailPage />} />
          <Route path="new" element={<NewTaxRefundPage />} />
          <Route path=":id/edit" element={<EditTaxRefundPage />} />
          <Route path=":id/add-invoices" element={<AddInvoicesToRefundPage />} />
          <Route path="dashboard" element={<TaxRefundDashboardPage />} />
        </Route>
        
        {/* 404 Sayfası */}
        <Route path="*" element={<NotFoundPage />} />
      </Route>
    </Routes>
  );
};

export default AppRoutes;
EOL

# Sayfa Bileşenleri
mkdir -p frontend/pages/tax-refund

# TaxRefundListPage
cat > frontend/pages/tax-refund/TaxRefundListPage.jsx << 'EOL'
import React from 'react';
import TaxRefundList from '../../components/tax-refund/TaxRefundList';

const TaxRefundListPage = () => {
  return (
    <div className="container mx-auto py-6 px-4">
      <h1 className="text-2xl font-semibold mb-6">KDV İadesi Talepleri</h1>
      <TaxRefundList />
    </div>
  );
};

export default TaxRefundListPage;
EOL

# TaxRefundDetailPage
cat > frontend/pages/tax-refund/TaxRefundDetailPage.jsx << 'EOL'
import React from 'react';
import TaxRefundDetail from '../../components/tax-refund/TaxRefundDetail';

const TaxRefundDetailPage = () => {
  return (
    <div className="container mx-auto py-6 px-4">
      <TaxRefundDetail />
    </div>
  );
};

export default TaxRefundDetailPage;
EOL

# NewTaxRefundPage
cat > frontend/pages/tax-refund/NewTaxRefundPage.jsx << 'EOL'
import React from 'react';
import NewTaxRefundForm from '../../components/tax-refund/NewTaxRefundForm';

const NewTaxRefundPage = () => {
  return (
    <div className="container mx-auto py-6 px-4">
      <h1 className="text-2xl font-semibold mb-6">Yeni KDV İadesi Talebi</h1>
      <NewTaxRefundForm />
    </div>
  );
};

export default NewTaxRefundPage;
EOL

# EditTaxRefundPage
cat > frontend/pages/tax-refund/EditTaxRefundPage.jsx << 'EOL'
import React from 'react';
import { useParams } from 'react-router-dom';
import NewTaxRefundForm from '../../components/tax-refund/NewTaxRefundForm';

const EditTaxRefundPage = () => {
  const { id } = useParams();
  
  return (
    <div className="container mx-auto py-6 px-4">
      <h1 className="text-2xl font-semibold mb-6">KDV İadesi Talebini Düzenle</h1>
      <NewTaxRefundForm refundId={id} />
    </div>
  );
};

export default EditTaxRefundPage;
EOL

# TaxRefundDashboardPage
cat > frontend/pages/tax-refund/TaxRefundDashboardPage.jsx << 'EOL'
import React from 'react';
import TaxRefundDashboard from '../../components/tax-refund/TaxRefundDashboard';

const TaxRefundDashboardPage = () => {
  return (
    <div className="container mx-auto py-6 px-4">
      <h1 className="text-2xl font-semibold mb-6">KDV İadesi Dashboard</h1>
      <TaxRefundDashboard />
    </div>
  );
};

export default TaxRefundDashboardPage;
EOL

# AddInvoicesToRefundPage
cat > frontend/pages/tax-refund/AddInvoicesToRefundPage.jsx << 'EOL'
import React, { useState, useEffect } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { TaxRefundService } from '../../services/TaxRefundService';
import { InvoiceService } from '../../services/InvoiceService';
import { formatDate, formatCurrency } from '../../utils/formatters';

const AddInvoicesToRefundPage = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  
  const [refund, setRefund] = useState(null);
  const [eligibleInvoices, setEligibleInvoices] = useState([]);
  const [selectedInvoices, setSelectedInvoices] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [searchParams, setSearchParams] = useState({
    query: '',
    dateFrom: '',
    dateTo: '',
    minAmount: '',
    maxAmount: '',
  });

  useEffect(() => {
    const fetchData = async () => {
      try {
        setLoading(true);
        
        // KDV iadesi talebini getir
        const refundData = await TaxRefundService.getRefundRequestById(id);
        setRefund(refundData);
        
        // Uygun faturaları getir
        await fetchEligibleInvoices();
        
      } catch (err) {
        setError('Veriler yüklenirken bir hata oluştu.');
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    fetchData();
  }, [id]);

  const fetchEligibleInvoices = async () => {
    try {
      setLoading(true);
      
      // Arama parametrelerini hazırla
      const params = {
        customer_id: refund?.customer_id,
        period_start: refund?.tax_period_start,
        period_end: refund?.tax_period_end,
        ...searchParams
      };
      
      // Faturaları getir
      const invoicesData = await InvoiceService.getEligibleInvoicesForRefund(params);
      setEligibleInvoices(invoicesData);
      
    } catch (err) {
      setError('Faturalar yüklenirken bir hata oluştu.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  const handleSearchParamChange = (e) => {
    const { name, value } = e.target;
    setSearchParams(prev => ({
      ...prev,
      [name]: value
    }));
  };

  const handleSearch = (e) => {
    e.preventDefault();
    fetchEligibleInvoices();
  };

  const handleCheckboxChange = (invoice) => {
    setSelectedInvoices(prev => {
      const isSelected = prev.some(item => item.id === invoice.id);
      
      if (isSelected) {
        return prev.filter(item => item.id !== invoice.id);
      } else {
        return [...prev, {
          id: invoice.id,
          invoice_number: invoice.invoice_number,
          refund_type: 'full',
          refund_amount: invoice.tax_amount
        }];
      }
    });
  };

  const handleRefundTypeChange = (invoiceId, refundType) => {
    setSelectedInvoices(prev => {
      return prev.map(item => {
        if (item.id === invoiceId) {
          const invoice = eligibleInvoices.find(inv => inv.id === invoiceId);
          return {
            ...item,
            refund_type: refundType,
            refund_amount: refundType === 'full' ? invoice.tax_amount : 0
          };
        }
        return item;
      });
    });
  };

  const handleRefundAmountChange = (invoiceId, amount) => {
    setSelectedInvoices(prev => {
      return prev.map(item => {
        if (item.id === invoiceId) {
          return {
            ...item,
            refund_amount: parseFloat(amount) || 0
          };
        }
        return item;
      });
    });
  };

  const handleSubmit = async () => {
    if (selectedInvoices.length === 0) {
      setError('Lütfen en az bir fatura seçin.');
      return;
    }

    try {
      setLoading(true);
      
      // Seçilen faturaları KDV iadesi talebine ekle
      for (const invoice of selectedInvoices) {
        await InvoiceService.addInvoiceToRefundRequest(id, invoice.id, {
          refund_type: invoice.refund_type,
          refund_amount: invoice.refund_amount
        });
      }
      
      // KDV iadesi detay sayfasına yönlendir
      navigate(`/tax-refunds/${id}`);
      
    } catch (err) {
      setError('Faturalar eklenirken bir hata oluştu.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  if (loading && !refund) return <div className="p-4 text-center">Yükleniyor...</div>;
  if (error) return <div className="p-4 text-center text-red-500">{error}</div>;
  if (!refund) return <div className="p-4 text-center">KDV iadesi talebi bulunamadı.</div>;

  return (
    <div className="container mx-auto py-6 px-4">
      <h1 className="text-2xl font-semibold mb-6">KDV İadesi Talebine Fatura Ekle</h1>
      
      <div className="bg-white shadow rounded-lg p-4 mb-6">
        <div className="mb-4">
          <h2 className="text-lg font-medium">Talep Bilgileri</h2>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mt-2">
            <div>
              <p className="text-sm text-gray-500">Referans No</p>
              <p className="font-medium">{refund.reference_number}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Dönem</p>
              <p className="font-medium">
                {formatDate(refund.tax_period_start)} - {formatDate(refund.tax_period_end)}
              </p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Müşteri</p>
              <p className="font-medium">{refund.customer?.name || '-'}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Toplam İade Tutarı</p>
              <p className="font-medium">{formatCurrency(refund.total_refund_amount)}</p>
            </div>
          </div>
        </div>
        
        <div>
          <h2 className="text-lg font-medium mb-2">Fatura Ara</h2>
          <form onSubmit={handleSearch} className="grid grid-cols-1 md:grid-cols-3 lg:grid-cols-5 gap-4">
            <div>
              <label htmlFor="query" className="block text-sm font-medium text-gray-700 mb-1">
                Arama
              </label>
              <input
                type="text"
                id="query"
                name="query"
                placeholder="Fatura no, tedarikçi..."
                className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
                value={searchParams.query}
                onChange={handleSearchParamChange}
              />
            </div>
            
            <div>
              <label htmlFor="dateFrom" className="block text-sm font-medium text-gray-700 mb-1">
                Başlangıç Tarihi
              </label>
              <input
                type="date"
                id="dateFrom"
                name="dateFrom"
                className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
                value={searchParams.dateFrom}
                onChange={handleSearchParamChange}
              />
            </div>
            
            <div>
              <label htmlFor="dateTo" className="block text-sm font-medium text-gray-700 mb-1">
                Bitiş Tarihi
              </label>
              <input
                type="date"
                id="dateTo"
                name="dateTo"
                className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
                value={searchParams.dateTo}
                onChange={handleSearchParamChange}
              />
            </div>
            
            <div>
              <label htmlFor="minAmount" className="block text-sm font-medium text-gray-700 mb-1">
                Min. Tutar
              </label>
              <input
                type="number"
                id="minAmount"
                name="minAmount"
                placeholder="0"
                className="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 sm:text-sm"
                value={searchParams.minAmount}
                onChange={handleSearchParamChange}
              />
            </div>
            
            <div className="flex items-end">
              <button
                type="submit"
                className="w-full px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                Ara
              </button>
            </div>
          </form>
        </div>
      </div>
      
      <div className="bg-white shadow rounded-lg p-4 mb-6">
        <h2 className="text-lg font-medium mb-4">Faturalar</h2>
        
        {eligibleInvoices.length === 0 ? (
          <div className="text-center py-4 text-gray-500">
            Uygun fatura bulunamadı.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="min-w-full divide-y divide-gray-200">
              <thead className="bg-gray-50">
                <tr>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    <span className="sr-only">Seç</span>
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Fatura No
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Tarih
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Tedarikçi
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Toplam Tutar
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    KDV Tutarı
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    İade Türü
                  </th>
                  <th scope="col" className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    İade Tutarı
                  </th>
                </tr>
              </thead>
              <tbody className="bg-white divide-y divide-gray-200">
                {eligibleInvoices.map((invoice) => {
                  const isSelected = selectedInvoices.some(item => item.id === invoice.id);
                  const selectedInvoice = selectedInvoices.find(item => item.id === invoice.id);
                  
                  return (
                    <tr key={invoice.id} className={isSelected ? 'bg-blue-50' : ''}>
                      <td className="px-6 py-4 whitespace-nowrap">
                        <input
                          type="checkbox"
                          checked={isSelected}
                          onChange={() => handleCheckboxChange(invoice)}
                          className="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                        />
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                        {invoice.invoice_number}
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        {formatDate(invoice.invoice_date)}
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        {invoice.supplier_name}
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        {formatCurrency(invoice.total_amount)}
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        {formatCurrency(invoice.tax_amount)}
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        {isSelected && (
                          <select
                            value={selectedInvoice.refund_type}
                            onChange={(e) => handleRefundTypeChange(invoice.id, e.target.value)}
                            className="block w-full px-2 py-1 text-sm border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
                          >
                            <option value="full">Tam İade</option>
                            <option value="partial">Kısmi İade</option>
                          </select>
                        )}
                      </td>
                      <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                        {isSelected && (
                          selectedInvoice.refund_type === 'full' ? (
                            formatCurrency(invoice.tax_amount)
                          ) : (
                            <input
                              type="number"
                              value={selectedInvoice.refund_amount}
                              onChange={(e) => handleRefundAmountChange(invoice.id, e.target.value)}
                              min="0"
                              max={invoice.tax_amount}
                              step="0.01"
                              className="block w-full px-2 py-1 text-sm border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
                            />
                          )
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
      
      <div className="flex justify-between items-center">
        <div>
          {selectedInvoices.length > 0 && (
            <p className="text-sm">
              <span className="font-medium">{selectedInvoices.length}</span> fatura seçildi,
              toplam <span className="font-medium">
                {formatCurrency(selectedInvoices.reduce((sum, invoice) => sum + parseFloat(invoice.refund_amount), 0))}
              </span> iade tutarı
            </p>
          )}
        </div>
        
        <div className="flex space-x-3">
          <button
            type="button"
            onClick={() => navigate(`/tax-refunds/${id}`)}
            className="px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            İptal
          </button>
          
          <button
            type="button"
            onClick={handleSubmit}
            disabled={loading || selectedInvoices.length === 0}
            className="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:bg-blue-300 disabled:cursor-not-allowed"
          >
            {loading ? 'İşleniyor...' : 'Faturaları Ekle'}
          </button>
        </div>
      </div>
    </div>
  );
};

export default AddInvoicesToRefundPage;
EOL

# Yapılandırma Dosyası
mkdir -p frontend
cat > frontend/config.js << 'EOL'
export const API_BASE_URL = process.env.REACT_APP_API_BASE_URL || 'http://localhost:8001/api/v1';
EOL

echo "KDV İadesi Modülü - Gün 4: Frontend Bileşenleri kurulumu tamamlandı!"
echo "-----------------------------------------------------------------------"
echo "Oluşturulan dosyalar:"
echo "* React Bileşenleri:"
echo "  - frontend/components/tax-refund/TaxRefundList.jsx"
echo "  - frontend/components/tax-refund/TaxRefundDetail.jsx"
echo "  - frontend/components/tax-refund/NewTaxRefundForm.jsx"
echo "  - frontend/components/tax-refund/TaxRefundDashboard.jsx"
echo "* Yardımcı Bileşenler:"
echo "  - frontend/components/common/ConfirmModal.jsx"
echo "  - frontend/components/common/FileUploadModal.jsx"
echo "  - frontend/components/common/Timeline.jsx"
echo "* Servis Dosyaları:"
echo "  - frontend/services/TaxRefundService.js"
echo "  - frontend/services/DocumentService.js"
echo "  - frontend/services/CustomerService.js"
echo "  - frontend/services/InvoiceService.js"
echo "* Sayfa Bileşenleri:"
echo "  - frontend/pages/tax-refund/* (Tüm sayfa bileşenleri)"
echo "* Yardımcı Fonksiyonlar:"
echo "  - frontend/utils/formatters.js"
echo "* Yapılandırma ve Rotalar:"
echo "  - frontend/config.js"
echo "  - frontend/routes.jsx"
echo ""
echo "Bu dosyaları frontend projenize entegre ettikten sonra, KDV İadesi Modülünün frontend kısmı kullanıma hazır olacaktır."
