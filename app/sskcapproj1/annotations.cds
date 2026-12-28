using SalesService as service from '../../srv/sales-service';

// ==========================================
// 1. List Report: filters, tabs, table
// ==========================================
annotate service.SalesOrders with @(
    Common.SemanticKey: [orderNo],

    UI.SelectionFields: [status_code, priority_code, customer_ID, orderDate],

    UI.LineItem: {
        // Colours the row marker on the left
        ![@UI.Criticality]: status.criticality,
        $value: [
            { Value: orderNo,       ![@UI.Importance]: #High },
            { Value: customer_ID,   ![@UI.Importance]: #High },
            { Value: status_code,   Criticality: status.criticality, ![@UI.Importance]: #High },
            { Value: priority_code, Criticality: priority.criticality, CriticalityRepresentation: #WithoutIcon },
            { Value: orderDate },
            { Value: deliveryDate },
            { $Type: 'UI.DataFieldForAnnotation', Target: '@UI.DataPoint#progress', Label: '{i18n>progress}' },
            { Value: totalAmount,   ![@UI.Importance]: #High },
            { $Type: 'UI.DataFieldForAction', Action: 'SalesService.copyOrder', Label: '{i18n>copyOrder}' }
        ]
    },

    // Default sorting and grouping
    UI.PresentationVariant: {
        SortOrder: [{ Property: orderNo, Descending: true }],
        Visualizations: ['@UI.LineItem']
    },

    // Tabs above the table (used by "views" in manifest.json)
    UI.SelectionPresentationVariant #all: {
        Text: '{i18n>allOrders}',
        SelectionVariant: { SelectOptions: [] },
        PresentationVariant: ![@UI.PresentationVariant]
    },
    UI.SelectionPresentationVariant #open: {
        Text: '{i18n>openOrders}',
        SelectionVariant: { SelectOptions: [{
            PropertyName: status_code, Ranges: [{ Sign: #I, Option: #EQ, Low: 'O' }]
        }] },
        PresentationVariant: ![@UI.PresentationVariant]
    },
    UI.SelectionPresentationVariant #toApprove: {
        Text: '{i18n>toApprove}',
        SelectionVariant: { SelectOptions: [{
            PropertyName: status_code, Ranges: [{ Sign: #I, Option: #EQ, Low: 'S' }]
        }] },
        PresentationVariant: ![@UI.PresentationVariant]
    }
);

// ==========================================
// 2. Object Page: header, sections, actions
// ==========================================
annotate service.SalesOrders with @(
    UI.HeaderInfo: {
        TypeName: '{i18n>salesOrder}',
        TypeNamePlural: '{i18n>salesOrders}',
        TypeImageUrl: 'sap-icon://sales-order',
        Title: { Value: orderNo },
        Description: { Value: customer.fullName }
    },

    // Key figures in the header
    UI.DataPoint #status:   { Value: status_code, Title: '{i18n>status}', Criticality: status.criticality },
    UI.DataPoint #total:    { Value: totalAmount, Title: '{i18n>totalAmount}' },
    UI.DataPoint #progress: { Value: status.progress, Title: '{i18n>progress}', TargetValue: 100,
                              Visualization: #Progress, Criticality: status.criticality },
    UI.DataPoint #delivery: {
        Value: daysToDelivery, Title: '{i18n>daysToDelivery}',
        Criticality: deliveryCriticality   // red when late, orange when close
    },
    UI.HeaderFacets: [
        { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#status' },
        { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#total' },
        { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#progress' },
        // Not useful once the order is finished
        { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#delivery',
          ![@UI.Hidden]: (status.code = 'D' or status.code = 'R' or status.code = 'X' or deliveryDate is null) }
    ],

    // Buttons. CAP adds the other status actions itself, from @from / @to
    UI.Identification: [
        { $Type: 'UI.DataFieldForAction', Action: 'SalesService.approve', Label: '{i18n>approve}', Criticality: #Positive },
        { $Type: 'UI.DataFieldForAction', Action: 'SalesService.rejectOrder', Label: '{i18n>rejectOrder}', Criticality: #Negative },
        { $Type: 'UI.DataFieldForAction', Action: 'SalesService.copyOrder', Label: '{i18n>copyOrder}' }
    ],
    // Only open orders can be edited or deleted
    UI.UpdateHidden: (status.code <> 'O'),
    UI.DeleteHidden: (status.code <> 'O'),

    UI.Facets: [
        {
            $Type: 'UI.CollectionFacet', ID: 'General', Label: '{i18n>generalInfo}',
            Facets: [
                { $Type: 'UI.ReferenceFacet', ID: 'Order', Label: '{i18n>orderDetails}', Target: '@UI.FieldGroup#order' },
                { $Type: 'UI.ReferenceFacet', ID: 'Terms', Label: '{i18n>datesTerms}',   Target: '@UI.FieldGroup#terms' },
                { $Type: 'UI.ReferenceFacet', ID: 'Admin', Label: '{i18n>administration}', Target: '@UI.FieldGroup#admin',
                  ![@UI.PartOfPreview]: false }   // behind "Show More"
            ]
        },
        { $Type: 'UI.ReferenceFacet', ID: 'Items', Label: '{i18n>items}', Target: 'items/@UI.LineItem' },
        { $Type: 'UI.ReferenceFacet', ID: 'Invoices', Label: '{i18n>invoices}', Target: 'invoices/@UI.LineItem',
          ![@UI.Hidden]: (status.code <> 'A' and status.code <> 'D') }
    ],
    UI.FieldGroup #order: { Data: [
        { Value: customer_ID },
        { Value: priority_code },
        { Value: note },
        { Value: rejectReason, ![@UI.Hidden]: (status.code <> 'R') }
    ] },
    UI.FieldGroup #terms: { Data: [
        { Value: orderDate },
        { Value: deliveryDate },
        { Value: currency_code },
        { Value: discount },
        { Value: totalAmount }
    ] },
    UI.FieldGroup #admin: { Data: [
        { Value: createdBy }, { Value: createdAt }, { Value: modifiedBy }, { Value: modifiedAt }
    ] }
);

// ==========================================
// 3. Behaviour: refresh, mandatory, confirm
// ==========================================
annotate service.SalesOrders with @(
    // After these change, the UI re-reads the target fields
    Common.SideEffects #discount: { SourceProperties: [discount], TargetProperties: ['totalAmount'] },
    Common.SideEffects #items:    { SourceEntities: [items],      TargetProperties: ['totalAmount'] }
) {
    // 7 = mandatory, 3 = optional: a high-priority order needs a delivery date
    deliveryDate @Common.FieldControl: (priority.code = 'H' ? 7 : 3);
    daysToDelivery @title: '{i18n>daysToDelivery}';
    deliveryCriticality @UI.Hidden;
};
// One side effect per field: with several source fields in one, the UI waits until all were changed
annotate service.SalesOrderItems with @(
    Common.SideEffects #product:  { SourceProperties: [product_ID],
        TargetProperties: ['unitPrice', 'totalPrice', 'salesOrder/totalAmount'] },
    Common.SideEffects #quantity: { SourceProperties: [quantity],
        TargetProperties: ['totalPrice', 'salesOrder/totalAmount'] },
    Common.SideEffects #price:    { SourceProperties: [unitPrice],
        TargetProperties: ['totalPrice', 'salesOrder/totalAmount'] }
);
annotate service.SalesOrders actions {
    // Every status change adds a history entry, so refresh that table too
    submit      @Common.SideEffects.TargetEntities: ['in/history'];
    approve     @Common.SideEffects.TargetEntities: ['in/history', 'in/invoices'];
    rejectOrder @Common.SideEffects.TargetEntities: ['in/history']
                (reason @title: '{i18n>rejectReason}' @UI.MultiLineText);
    hold        @Common.SideEffects.TargetEntities: ['in/history'];
    resume      @Common.SideEffects.TargetEntities: ['in/history'];
    ship        @Common.SideEffects.TargetEntities: ['in/history'];
    // IsActionCritical asks "Are you sure?" first
    cancel      @Common.SideEffects.TargetEntities: ['in/history'] @Common.IsActionCritical: true;
};

// ==========================================
// 4. Items: sub-table and item page
// ==========================================
annotate service.SalesOrderItems with @(
    UI.HeaderInfo: {
        TypeName: '{i18n>item}', TypeNamePlural: '{i18n>items}',
        Title: { Value: product.name }
    },
    UI.LineItem: [
        { Value: product_ID,  ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '18rem' } },
        { Value: quantity,    ![@UI.Importance]: #High },
        { Value: unitPrice },
        { Value: totalPrice,  ![@UI.Importance]: #High }
    ],
    UI.FieldGroup #details: { Data: [
        { Value: product_ID }, { Value: quantity }, { Value: unitPrice }, { Value: totalPrice }
    ] },
    UI.Facets: [
        { $Type: 'UI.ReferenceFacet', ID: 'ItemDetails', Label: '{i18n>generalInfo}', Target: '@UI.FieldGroup#details' }
    ]
);

annotate service.StatusHistory with @(
    UI.LineItem: [{ Value: status, Criticality: statusInfo.criticality }, { Value: user }, { Value: timestamp }],
    UI.PresentationVariant: { SortOrder: [{ Property: timestamp, Descending: true }], Visualizations: ['@UI.LineItem'] }
) {
    status    @title: '{i18n>status}' @Common: { Text: statusInfo.name, TextArrangement: #TextOnly };
    user      @title: '{i18n>changedBy}';
    timestamp @title: '{i18n>changedAt}';
};

annotate service.Invoices with @(
    UI.LineItem: [
        { Value: invoiceNo }, { Value: netAmount }, { Value: taxAmount },
        { Value: grossAmount }, { Value: dueDate }, { Value: status }
    ]
);

// ==========================================
// 5. Value helps (F4) and readable names
// ==========================================
annotate service.SalesOrders with {
    customer @(
        Common.Text: customer.fullName,
        Common.TextArrangement: #TextOnly,
        Common.ValueList: {
            CollectionPath: 'Customers',
            SearchSupported: true,
            Parameters: [
                { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: customer_ID, ValueListProperty: 'ID' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'email' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'phone' }
            ]
        }
    );
    // Few fixed values: show a dropdown, not a dialog
    status   @Common: { Text: status.name,   TextArrangement: #TextOnly, ValueListWithFixedValues };
    priority @Common: { Text: priority.name, TextArrangement: #TextOnly, ValueListWithFixedValues };
    currency @(
        Common.ValueList: {
            CollectionPath: 'Currencies',
            Parameters: [
                { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: currency_code, ValueListProperty: 'code' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'symbol' }
            ]
        }
    );
};
annotate service.SalesOrderItems with {
    product @(
        Common.Text: product.name,
        Common.TextArrangement: #TextOnly,
        Common.ValueList: {
            CollectionPath: 'Products',
            Parameters: [
                { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: product_ID, ValueListProperty: 'ID' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'price' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'stock' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'category_ID' }
            ]
        }
    );
};
annotate service.Customers with { ID @Common.Text: fullName @Common.TextArrangement: #TextOnly; };
annotate service.Products with {
    ID       @Common.Text: name @Common.TextArrangement: #TextOnly;
    category @Common.Text: category.name @Common.TextArrangement: #TextOnly;
};

// ==========================================
// 6. Contact card, opened by clicking the customer
// ==========================================
annotate service.Customers with @(
    UI.HeaderInfo: { TypeName: '{i18n>customer}', TypeNamePlural: '{i18n>customer}', Title: { Value: fullName } },
    UI.FieldGroup #contact: { Data: [{ Value: email }, { Value: phone }, { Value: address }] },
    UI.QuickViewFacets: [{ $Type: 'UI.ReferenceFacet', Label: '{i18n>contact}', Target: '@UI.FieldGroup#contact' }]
);
