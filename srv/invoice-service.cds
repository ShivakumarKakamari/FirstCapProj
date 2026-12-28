using { ssk.sales as db } from '../db/schema';

// Internal only: no URL, callable from other services
@protocol: 'none'
service InvoiceService {
    entity Invoices as projection on db.invoices;
    action createInvoice(orderID : UUID);
    action markOverdue();
}
