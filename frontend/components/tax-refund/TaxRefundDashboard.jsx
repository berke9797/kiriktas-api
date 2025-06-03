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
