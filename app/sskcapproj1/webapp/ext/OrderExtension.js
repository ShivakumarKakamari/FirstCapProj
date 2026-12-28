sap.ui.define(["sap/m/library", "sap/m/MessageToast"], function (mobileLibrary, MessageToast) {
    "use strict";

    return {
        // Custom header button: opens a prepared email
        emailOrder: async function (context) {
            const order = await context.requestObject();
            if (!order) {
                MessageToast.show("No order selected");
                return;
            }
            mobileLibrary.URLHelper.triggerEmail(
                "", "Sales order " + order.orderNo,
                "Total: " + order.totalAmount + " " + order.currency_code
            );
        }
    };
});
