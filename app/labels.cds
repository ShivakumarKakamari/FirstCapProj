using { ssk.sales as db } from '../db/schema';

// Labels live once, on the model. Every app and service inherits them.
annotate db.salesOrders with {
    ID @UI.Hidden;
    orderNo @title: '{i18n>orderNo}';         customer @title: '{i18n>customer}';
    orderDate @title: '{i18n>orderDate}';     deliveryDate @title: '{i18n>deliveryDate}';
    status @title: '{i18n>status}';           priority @title: '{i18n>priority}';
    discount @title: '{i18n>discount}' @Measures.Unit: '%';
    totalAmount @title: '{i18n>totalAmount}' @Measures.ISOCurrency: currency_code;
    note @title: '{i18n>note}' @UI.MultiLineText;
    rejectReason @title: '{i18n>rejectReason}';
}
annotate db.salesOrderItems with {
    ID @UI.Hidden;                            product @title: '{i18n>product}';
    quantity @title: '{i18n>quantity}';
    unitPrice @title: '{i18n>unitPrice}' @Measures.ISOCurrency: salesOrder.currency_code;
    totalPrice @title: '{i18n>totalPrice}' @Measures.ISOCurrency: salesOrder.currency_code;
}
annotate db.customers with {
    ID @title: '{i18n>customer}';             fullName @title: '{i18n>fullName}';
    firstName @title: '{i18n>firstName}';     lastName @title: '{i18n>lastName}';
    email @title: '{i18n>email}' @Communication.IsEmailAddress;
    phone @title: '{i18n>phone}' @Communication.IsPhoneNumber;
    address @title: '{i18n>address}';         creditLimit @title: '{i18n>creditLimit}';
}
annotate db.products with {
    ID @title: '{i18n>product}';              name @title: '{i18n>name}';
    description @title: '{i18n>description}' @UI.MultiLineText;
    price @title: '{i18n>price}' @Measures.ISOCurrency: currency_code;
    stock @title: '{i18n>stock}';             minStock @title: '{i18n>minStock}';
    category @title: '{i18n>category}';       supplier @title: '{i18n>supplier}';
    stockCriticality @UI.Hidden;
}
annotate db.productPrices with {
    price @title: '{i18n>price}' @Measures.ISOCurrency: currency_code;
    validFrom @title: '{i18n>validFrom}';     validTo @title: '{i18n>validTo}';
}
annotate db.reviews with {
    rating @title: '{i18n>rating}';  title @title: '{i18n>title}';  text @title: '{i18n>text}' @UI.MultiLineText;
}
annotate db.categories with { ID @title: '{i18n>category}';  name @title: '{i18n>name}'; }
annotate db.suppliers with {
    ID @title: '{i18n>supplier}';             name @title: '{i18n>supplier}';
    contact @title: '{i18n>contact}';         email @title: '{i18n>email}';
    phone @title: '{i18n>phone}';
}
annotate db.invoices with {
    invoiceNo @title: '{i18n>invoiceNo}';     dueDate @title: '{i18n>dueDate}';
    netAmount @title: '{i18n>netAmount}' @Measures.ISOCurrency: currency_code;
    taxAmount @title: '{i18n>taxAmount}' @Measures.ISOCurrency: currency_code;
    grossAmount @title: '{i18n>grossAmount}' @Measures.ISOCurrency: currency_code;
    status @title: '{i18n>status}';
}
annotate db.orderStatuses with { progress @title: '{i18n>progress}' @Measures.Unit: '%'; criticality @UI.Hidden; }
annotate db.priorities with { criticality @UI.Hidden; }
