using { ssk.sales as db } from '../db/schema';
using { sap.common as common } from '@sap/cds/common';

@requires: 'authenticated-user'
service SalesService @(path:'/sales') {

    // ---------- Orders: draft editing + status flow ----------
    @odata.draft.enabled
    @cds.search: { orderNo, customer.firstName, customer.lastName, note }
    entity SalesOrders as projection on db.salesOrders {
        *,
        history : Association to many StatusHistory on history.up_.ID = ID,
        // virtual: filled in sales-service.js, never stored
        virtual null as daysToDelivery : Integer,
        virtual null as deliveryCriticality : Integer
    } excluding { transitions_ } actions {
        // @from / @to: CAP checks and sets the status, no code needed
        @from: #Open                  @to: #Submitted      action submit();
        @from: #Submitted             @to: #Approved       action approve();
        @from: #Submitted             @to: #Rejected       action rejectOrder(reason : String(200) @mandatory);
        @from: [#Submitted, #Approved] @to: #OnHold        action hold();
        @from: #OnHold                @to: $flow.previous  action resume();
        @from: #Approved              @to: #Shipped        action ship();
        @from: [#Open, #Submitted]    @to: #Cancelled      action cancel();

        action copyOrder() returns SalesOrders;
    };

    entity SalesOrderItems as projection on db.salesOrderItems;
    @readonly entity StatusHistory as projection on db.salesOrders.transitions_ {
        *, statusInfo : Association to one db.orderStatuses on statusInfo.code = status
    };

    // ---------- Read-mostly data for value helps ----------
    entity Products   as projection on db.products excluding { prices, reviews };
    entity Customers  as projection on db.customers;
    @readonly entity Invoices as projection on db.invoices;
    @readonly entity Categories as projection on db.categories;

    // f4 help for currency
    entity Currencies as projection on common.Currencies {
        key code,
        name,
        symbol
    }

    // ---------- Unbound function and event ----------
    function orderKpis() returns {
        openOrders : Integer;
        onHold     : Integer;
        shippedRevenue : db.Amount;
    };

    event OrderApproved {
        orderID     : UUID;
        orderNo     : String;
        totalAmount : db.Amount;
    }
}

// The element that holds the status for @from / @to
annotate SalesService.SalesOrders with {
    status     @flow.status;
    modifiedAt @odata.etag;     // two users cannot silently overwrite each other
}

// ---------- Validation without code ----------
annotate SalesService.SalesOrders with {
    customer     @mandatory @assert.target;
    currency     @mandatory;
    orderNo      @readonly;
    totalAmount  @readonly;
    rejectReason @readonly;
    discount     @assert.range: [0, 50];
    deliveryDate @assert: (case
        when deliveryDate < date(orderDate) then 'DELIVERY_BEFORE_ORDER'
        when priority.code = 'H' and deliveryDate is null then 'DELIVERY_REQUIRED'
    end);
}
annotate SalesService.SalesOrderItems with {
    product    @mandatory @assert.target;
    quantity   @mandatory @assert: (case when quantity <= 0 then 'QUANTITY_POSITIVE' end);
    totalPrice @readonly;
}

// ---------- Who may do what ----------
annotate SalesService.SalesOrders with @restrict: [
    { grant: 'READ',   to: ['SalesManager', 'Auditor'] },
    { grant: ['CREATE', 'UPDATE', 'DELETE', 'submit', 'approve', 'rejectOrder', 'hold', 'resume', 'ship',
              'cancel', 'copyOrder'], to: 'SalesManager' },
    { grant: 'CREATE', to: 'SalesRep' },
    // Reps only see and change their own orders
    { grant: ['READ', 'UPDATE', 'DELETE', 'submit', 'cancel', 'copyOrder'], to: 'SalesRep',
      where: (createdBy = $user) }
];
annotate SalesService.SalesOrderItems with @restrict: [
    { grant: 'READ', to: ['SalesManager', 'Auditor'] },
    { grant: ['CREATE', 'UPDATE', 'DELETE'], to: 'SalesManager' },
    { grant: ['READ', 'CREATE', 'UPDATE', 'DELETE'], to: 'SalesRep', where: (salesOrder.createdBy = $user) }
];
annotate SalesService.Invoices with @restrict: [
    { grant: 'READ', to: ['SalesManager', 'Auditor'] },
    { grant: 'READ', to: 'SalesRep', where: (salesOrder.createdBy = $user) }
];
annotate SalesService.StatusHistory with @restrict: [
    { grant: 'READ', to: ['SalesManager', 'Auditor'] },
    { grant: 'READ', to: 'SalesRep', where: (up_.createdBy = $user) }
];
annotate SalesService.Products  with @restrict: [{ grant: 'READ' }, { grant: 'WRITE', to: 'SalesManager' }];
annotate SalesService.Customers with @restrict: [{ grant: 'READ' }, { grant: 'WRITE', to: 'SalesManager' }];
annotate SalesService.Currencies with @readonly;
