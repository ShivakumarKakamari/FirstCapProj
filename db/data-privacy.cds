using { ssk.sales as db } from './schema';

// Personal data: @cap-js/audit-logging records changes to these fields,
// and also every read of a field marked as sensitive.
annotate db.customers with @PersonalData: { EntitySemantics: 'DataSubject', DataSubjectRole: 'Customer' } {
    ID          @PersonalData.FieldSemantics: 'DataSubjectID';
    firstName   @PersonalData.IsPotentiallyPersonal;
    lastName    @PersonalData.IsPotentiallyPersonal;
    email       @PersonalData.IsPotentiallyPersonal;
    phone       @PersonalData.IsPotentiallyPersonal;
    address     @PersonalData.IsPotentiallyPersonal;
    creditLimit @PersonalData.IsPotentiallySensitive;
}
