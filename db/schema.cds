namespace ssk.sales;

using { cuid, managed, Currency } from '@sap/cds/common';

entity products : cuid, managed {
    key ID : UUID;
    name : localized String(100) not null;
    description : localized String(500);
    price : Decimal(10,2);
    stock : Integer;
    currency : Currency;
}

entity customers : cuid, managed {
    key ID : UUID;
    firstName : String(50) not null;
    lastName : String(50) not null;
    email : String(100);
    phone : String(20);
    address : String(200);
}
entity salesOrders : cuid, managed {
    key ID : UUID;
    customer : Association to customers;
    orderDate : DateTime;
    totalAmount : Decimal(10,2);
    currency : Currency;
    items : Composition of many salesOrderItems on items.salesOrder = $self;
}
entity salesOrderItems : cuid, managed {
    key ID : UUID;
    salesOrder : Association to salesOrders;
    product : Association to products;
    quantity : Integer;
    unitPrice : Decimal(10,2);
    totalPrice : Decimal(10,2);
}