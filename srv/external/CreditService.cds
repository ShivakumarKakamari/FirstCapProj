// The API of another system. Normally you import it: cds import <metadata.edmx>
@cds.external
service CreditService {
    action checkCredit(customerID : UUID, amount : Decimal(10,2), creditLimit : Decimal(10,2)) returns {
        approved : Boolean;
        limit    : Decimal(10,2);
    };
}
