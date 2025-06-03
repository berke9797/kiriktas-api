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
