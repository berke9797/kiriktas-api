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
