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
