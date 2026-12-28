namespace ssk.sales;

using { cuid, managed, temporal, Currency, Country, sap.common.CodeList, sap.common.FlowHistory } from '@sap/cds/common';
using { Attachments } from '@cap-js/attachments';

// ---------- Reusable types ----------
type Amount     : Decimal(10,2);
type Email      : String(100) @assert.format: '^[^@\s]+@[^@\s]+\.[^@\s]+$';
type Rating     : Integer @assert.range: [1, 5];
type StatusCode : String(1) enum {
    Open = 'O'; Submitted = 'S'; Approved = 'A'; OnHold = 'H';
    Shipped = 'D'; Rejected = 'R'; Cancelled = 'X';
}

// ---------- Code lists (small lookup tables) ----------
entity orderStatuses : CodeList {
    key code        : StatusCode;
        criticality : Integer; // 0 grey, 1 red, 2 orange, 3 green, 5 blue
        progress    : Integer; // 0-100, drives the progress bar
}
entity priorities : CodeList {
    key code        : String(1);
        criticality : Integer;
}

entity exchangeRates {                 // sample rates, used by the analytics
    key code  : String(3);
        toUSD : Decimal(12,6) not null;
}

// ---------- Master data ----------
entity categories : managed {           // a tree: each category may have a parent
    key ID       : Integer;
        name     : localized String(100) not null;
        parent   : Association to categories;
        children : Composition of many categories on children.parent = $self;
}

entity suppliers : cuid, managed {
    name     : String(100) not null;
    contact  : String(100);
    email    : Email;
    phone    : String(20);
    address  {                          // structured element -> address_street, ...
        street : String(100);
        city   : String(60);
    };
    country  : Country;
    products : Association to many products on products.supplier = $self;
}

entity products : cuid, managed {
    key ID : UUID;
    name : localized String(100) not null;
    description : localized String(500);
    price : Amount;
    stock : Integer;
    currency : Currency;
    minStock : Integer default 20;
    category : Association to categories;
    supplier : Association to suppliers;
    prices : Composition of many productPrices on prices.product = $self;
    reviews : Composition of many reviews on reviews.product = $self;
    ratingSummary : Association to one productRatings on ratingSummary.product_ID = ID;
    // calculated on read: no column in the table
    stockCriticality : Integer = case when stock <= 0 then 1 when stock < minStock then 2 else 3 end;
}

entity productPrices : cuid, temporal { // time-dependent: validFrom / validTo
    product  : Association to products;
    price    : Amount not null;
    currency : Currency;
}

entity reviews : cuid, managed {
    product : Association to products;
    rating  : Rating not null;
    title   : String(100);
    text    : String(1000);
}

// A view: average rating per product
entity productRatings as select from reviews {
    key product.ID as product_ID,
        round(avg(rating), 1) as average : Decimal(2,1),
        count(*) as total : Integer
} group by product.ID;

entity customers : cuid, managed {
    key ID : UUID;
    firstName : String(50) not null;
    lastName : String(50) not null;
    fullName : String(101) = firstName || ' ' || lastName;
    email : Email;
    phone : String(20);
    address : String(200);
    country : Country;
    creditLimit : Amount default 10000;
    orders : Association to many salesOrders on orders.customer = $self;
}

// ---------- Transactional data ----------
// FlowHistory adds transitions_: every status change with user and time
entity salesOrders : cuid, managed, FlowHistory {
    key ID : UUID;
    orderNo : String(12);
    customer : Association to customers;
    orderDate : DateTime;
    deliveryDate : Date;
    status : Association to orderStatuses default 'O';
    priority : Association to priorities default 'M';
    discount : Decimal(4,1) default 0;  // percent
    totalAmount : Amount;
    currency : Currency;
    exchangeRate : Association to one exchangeRates on exchangeRate.code = currency.code;
    note : String(1000);
    rejectReason : String(200);
    items : Composition of many salesOrderItems on items.salesOrder = $self;
    attachments : Composition of many Attachments;
    invoices : Association to many invoices on invoices.salesOrder = $self;
}

entity salesOrderItems : cuid, managed {
    key ID : UUID;
    salesOrder : Association to salesOrders;
    product : Association to products;
    quantity : Integer;
    unitPrice : Amount;
    totalPrice : Amount;
}

entity invoices : cuid, managed {
    invoiceNo   : String(12);
    salesOrder  : Association to salesOrders;
    netAmount   : Amount;
    taxAmount   : Amount;
    grossAmount : Amount = netAmount + taxAmount stored; // calculated on write: a real column
    currency    : Currency;
    dueDate     : Date;
    status      : String(10) enum { open; paid; overdue } default 'open';
}
