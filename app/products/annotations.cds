using CatalogService as service from '../../srv/catalog-service';

annotate service.Products with @(
    UI.SelectionFields: [category_ID, supplier_ID],
    UI.HeaderInfo: {
        TypeName: '{i18n>product}', TypeNamePlural: '{i18n>products}',
        TypeImageUrl: 'sap-icon://product',
        Title: { Value: name }, Description: { Value: category.name }
    },
    UI.LineItem: [
        { Value: name, ![@UI.Importance]: #High },
        { Value: category_ID },
        { $Type: 'UI.DataFieldForAnnotation', Target: 'supplier/@Communication.Contact', Label: '{i18n>supplier}' },
        { $Type: 'UI.DataFieldForAnnotation', Target: '@UI.DataPoint#rating', Label: '{i18n>rating}',
          ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '10rem' } },
        { Value: stock, Criticality: stockCriticality, ![@UI.Importance]: #High },
        { Value: price, ![@UI.Importance]: #High },
        { $Type: 'UI.DataFieldForAction', Action: 'CatalogService.addReview', Label: '{i18n>addReview}' }
    ],
    UI.DataPoint #rating: { Value: averageRating, Title: '{i18n>averageRating}', TargetValue: 5, Visualization: #Rating },
    UI.DataPoint #price:  { Value: price, Title: '{i18n>price}' },
    UI.DataPoint #stock:  { Value: stock, Title: '{i18n>stock}', TargetValue: minStock, Criticality: stockCriticality },
    // Micro chart: stock compared with the minimum
    UI.Chart #stock: {
        ChartType: #Bullet, Title: '{i18n>stock}',
        Measures: [stock],
        MeasureAttributes: [{ Measure: stock, Role: #Axis1, DataPoint: '@UI.DataPoint#stock' }]
    },
    UI.HeaderFacets: [
        { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#rating' },
        { $Type: 'UI.ReferenceFacet', Target: '@UI.DataPoint#price' },
        { $Type: 'UI.ReferenceFacet', Target: '@UI.Chart#stock' }
    ],
    UI.Identification: [
        { $Type: 'UI.DataFieldForAction', Action: 'CatalogService.addReview', Label: '{i18n>addReview}' }
    ],
    UI.FieldGroup #general: { Data: [
        { Value: name }, { Value: description }, { Value: category_ID }, { Value: supplier_ID }
    ] },
    UI.FieldGroup #stock: { Data: [
        { Value: price }, { Value: currency_code }, { Value: stock }, { Value: minStock }
    ] },
    UI.Facets: [
        { $Type: 'UI.CollectionFacet', ID: 'General', Label: '{i18n>generalInfo}', Facets: [
            { $Type: 'UI.ReferenceFacet', ID: 'Main',  Target: '@UI.FieldGroup#general' },
            { $Type: 'UI.ReferenceFacet', ID: 'Stock', Target: '@UI.FieldGroup#stock' }
        ] },
        { $Type: 'UI.ReferenceFacet', ID: 'Prices',  Label: '{i18n>currentPrice}', Target: 'prices/@UI.LineItem' },
        { $Type: 'UI.ReferenceFacet', ID: 'Reviews', Label: '{i18n>reviews}', Target: 'reviews/@UI.LineItem' }
    ]
) {
    averageRating @title: '{i18n>averageRating}';
    // Value help shown as a tree, thanks to @hierarchy on Categories
    category @Common: {
        Text: category.name, TextArrangement: #TextOnly,
        ValueList: {
            CollectionPath: 'Categories',
            PresentationVariantQualifier: 'tree',
            Parameters: [
                { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: category_ID, ValueListProperty: 'ID' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' }
            ]
        }
    };
    supplier @Common: {
        Text: supplier.name, TextArrangement: #TextOnly,
        ValueList: {
            CollectionPath: 'Suppliers',
            Parameters: [
                { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: supplier_ID, ValueListProperty: 'ID' },
                { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'contact' }
            ]
        }
    };
};

// The bound action changes the reviews: refresh them and the average
annotate service.Products actions {
    addReview @Common.SideEffects: { TargetEntities: ['in/reviews'], TargetProperties: ['in/averageRating'] };
};

annotate service.Categories with @(
    UI.PresentationVariant #tree: {
        RecursiveHierarchyQualifier: 'CategoriesHierarchy',
        Visualizations: ['@UI.LineItem']
    },
    UI.LineItem: [{ Value: name }]
) { ID @Common.Text: name @Common.TextArrangement: #TextOnly; };

annotate service.Suppliers with @(
    Communication.Contact: {
        fn: name, role: contact,
        email: [{ type: #work, address: email }],
        tel:   [{ type: #work, uri: phone }]
    }
) { ID @Common.Text: name @Common.TextArrangement: #TextOnly; };

annotate service.Prices with @UI.LineItem: [{ Value: price }, { Value: validFrom }, { Value: validTo }];

annotate service.Reviews with @(
    UI.DataPoint #rating: { Value: rating, TargetValue: 5, Visualization: #Rating },
    UI.LineItem: [
        { $Type: 'UI.DataFieldForAnnotation', Target: '@UI.DataPoint#rating', Label: '{i18n>rating}',
          ![@UI.Importance]: #High, ![@HTML5.CssDefaults]: { width: '10rem' } },
        { Value: title }, { Value: text }, { Value: createdBy }, { Value: createdAt }
    ],
    UI.PresentationVariant: { SortOrder: [{ Property: createdAt, Descending: true }], Visualizations: ['@UI.LineItem'] }
);
