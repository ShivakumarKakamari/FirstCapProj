sap.ui.define([
    "sap/fe/test/JourneyRunner",
	"ssk/sskcapproj1/test/integration/pages/SalesOrdersList.gen",
	"ssk/sskcapproj1/test/integration/pages/SalesOrdersObjectPage.gen",
	"ssk/sskcapproj1/test/integration/pages/SalesOrderItemsObjectPage.gen"
], function (JourneyRunner, SalesOrdersListGenerated, SalesOrdersObjectPageGenerated, SalesOrderItemsObjectPageGenerated) {
    'use strict';

    const runner = new JourneyRunner({
        launchUrl: sap.ui.require.toUrl('ssk/sskcapproj1') + '/test/flp.html#app-preview',
        pages: {
			onTheSalesOrdersListGenerated: SalesOrdersListGenerated,
			onTheSalesOrdersObjectPageGenerated: SalesOrdersObjectPageGenerated,
			onTheSalesOrderItemsObjectPageGenerated: SalesOrderItemsObjectPageGenerated
        },
        async: true
    });

    return runner;
});

