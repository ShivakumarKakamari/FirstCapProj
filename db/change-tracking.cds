using { ssk.sales as db } from './schema';

// @cap-js/change-tracking records old and new values, and adds a "Change History" section to the UI.
annotate db.salesOrders with @changelog: [orderNo] {
    status       @changelog: [status.name];
    priority     @changelog: [priority.name];
    deliveryDate @changelog;
    discount     @changelog;
    totalAmount  @changelog;
}
annotate db.salesOrderItems with @changelog: [product.name] {
    quantity  @changelog;
    unitPrice @changelog;
}
annotate db.products with @changelog: [name] {
    price @changelog;
    stock @changelog;
}
