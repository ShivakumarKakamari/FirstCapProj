using { ssk.sales as db } from '../db/schema';

@requires: ['SalesManager', 'Auditor']
service AnalyticsService @(path:'/analytics') {

    // One flat row per order item: the base for charts and grouping
    @readonly
    entity SalesFacts as select from db.salesOrderItems {
        key ID,
            salesOrder.orderNo                as orderNo,
            salesOrder.status.name            as status,
            salesOrder.customer.fullName      as customer,
            salesOrder.customer.country.name  as country,
            product.name                      as product,
            product.category.name             as category,
            year(salesOrder.orderDate)        as year  : Integer,
            month(salesOrder.orderDate)       as month : Integer,
            quantity,
            // Different currencies cannot be added up, so convert everything to USD first
            totalPrice * salesOrder.exchangeRate.toUSD as revenue : db.Amount
    } where salesOrder.status.code not in ('R', 'X');
}

annotate AnalyticsService.SalesFacts with @(
    Aggregation.ApplySupported: {
        Transformations       : ['aggregate', 'topcount', 'bottomcount', 'identity', 'concat', 'groupby', 'filter', 'search'],
        GroupableProperties   : [orderNo, status, customer, country, product, category, year, month],
        AggregatableProperties: [{ Property: revenue }, { Property: quantity }]
    },
    Aggregation.CustomAggregate #revenue : 'Edm.Decimal',
    Aggregation.CustomAggregate #quantity: 'Edm.Int32'
) {
    revenue  @Analytics.Measure @Aggregation.default: #SUM;
    quantity @Analytics.Measure @Aggregation.default: #SUM;
};
