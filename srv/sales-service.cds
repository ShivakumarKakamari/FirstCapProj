using { ssk.sales as db } from '../db/schema';
using { sap.common as common } from '@sap/cds/common';

service SalesService @(path:'/sales') {
    entity Products as projection on db.products;
    entity Customers as projection on db.customers;
    @odata.draft.enabled
    entity SalesOrders as projection on db.salesOrders;
    entity SalesOrderItems as projection on db.salesOrderItems;

// f4 help for currency
    entity Currencies as projection on common.Currencies {
        key code,
        name,
        symbol
    }
}