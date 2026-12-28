using { ssk.sales as db } from '../db/schema';

@requires: 'authenticated-user'
service CatalogService @(path:'/catalog') {

    @odata.draft.enabled
    @cds.search: { name, description, category.name }
    @restrict: [
        { grant: ['READ', 'addReview'] },
        { grant: 'WRITE', to: 'SalesManager' }
    ]
    entity Products as projection on db.products {
        *,
        ratingSummary.average as averageRating   // path expression: CAP creates the join
    } actions {
        action addReview(
            rating : db.Rating @mandatory @title: '{i18n>rating}',
            title  : String(100) @title: '{i18n>title}',
            text   : String(1000) @title: '{i18n>text}' @UI.MultiLineText
        );
    };

    @readonly entity Prices     as projection on db.productPrices;
    @readonly entity Reviews    as projection on db.reviews;
    @readonly entity Suppliers  as projection on db.suppliers;

    // Shown as a tree. CAP finds the parent association itself.
    @readonly @hierarchy
    entity Categories as projection on db.categories excluding { children };
}
