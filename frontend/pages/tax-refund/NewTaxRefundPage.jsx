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
