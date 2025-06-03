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
