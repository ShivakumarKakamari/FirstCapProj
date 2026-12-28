using AnalyticsService as service from '../../srv/analytics-service';

annotate service.SalesFacts with @(
    UI.HeaderInfo: { TypeName: '{i18n>salesOrder}', TypeNamePlural: '{i18n>salesOrders}' },
    UI.SelectionFields: [category, country, status, year],

    // A measure the chart can use: sum of revenue
    Analytics.AggregatedProperty #revenueSum: {
        Name: 'revenueSum', AggregationMethod: 'sum', AggregatableProperty: revenue,
        ![@Common.Label]: '{i18n>revenue}'
    },
    UI.Chart: {
        Title: '{i18n>revenueByCategory}',
        ChartType: #Column,
        Dimensions: [category, country],
        DimensionAttributes: [
            { Dimension: category, Role: #Category },
            { Dimension: country,  Role: #Series }
        ],
        DynamicMeasures: ['@Analytics.AggregatedProperty#revenueSum'],
        MeasureAttributes: [{ DynamicMeasure: '@Analytics.AggregatedProperty#revenueSum', Role: #Axis1 }]
    },
    UI.LineItem: [
        { Value: category }, { Value: product }, { Value: customer }, { Value: country },
        { Value: status }, { Value: orderNo }, { Value: quantity }, { Value: revenue }
    ],
    // Rows grouped by category, with subtotals
    UI.PresentationVariant: {
        GroupBy: [category], Total: [revenue, quantity],
        Visualizations: ['@UI.Chart', '@UI.LineItem']
    },
    // Small bar chart inside the filter bar
    UI.Chart #byCountry: {
        ChartType: #Bar, Dimensions: [country],
        DynamicMeasures: ['@Analytics.AggregatedProperty#revenueSum']
    },
    UI.PresentationVariant #byCountry: { Visualizations: ['@UI.Chart#byCountry'] }
) {
    ID @UI.Hidden;
    orderNo @title: '{i18n>orderNo}';    status @title: '{i18n>status}';     customer @title: '{i18n>customer}';
    country @title: '{i18n>country}' @Common.ValueList #visualFilter: {
        CollectionPath: 'SalesFacts', PresentationVariantQualifier: 'byCountry',
        Parameters: [
            { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: country, ValueListProperty: 'country' }
        ]
    };
    product @title: '{i18n>product}';    category @title: '{i18n>category}';
    year @title: '{i18n>year}';          month @title: '{i18n>month}';
    quantity @title: '{i18n>quantity}';  revenue @title: '{i18n>revenue}';
};
