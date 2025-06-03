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
