using { ssk.sales as db } from '../db/schema';

// Same model, different protocol: plain REST/JSON, open to everyone
@requires: 'any'
service ShopService @(protocol: 'rest', path: '/rest/shop') {
    @readonly entity Products as projection on db.products {
        key ID, name, price, currency.code as currency
    };
    annotate Products with @changelog: false; // no history on the public API
    function inStock(product : UUID) returns Boolean;
}
