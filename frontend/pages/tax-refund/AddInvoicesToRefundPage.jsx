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
