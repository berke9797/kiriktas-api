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
