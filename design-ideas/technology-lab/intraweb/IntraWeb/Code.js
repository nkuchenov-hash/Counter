"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Code {
        Page = null;
        constructor(aPage) {
            this.Page = aPage;
            const xPageName = aPage.PageClass.split('.').pop();
            if (this.constructor.name !== xPageName)
                throw Error('Code class does not match page class. ' + this.constructor.name + ', ' + xPageName);
        }
        EventSender;
        DOM;
        Show() { IntraWeb.App.PageMgr.Show(this.Page); }
        Hide() { IntraWeb.App.PageMgr.Hide(this.Page); }
        PageHasChanges() {
            return this.Page.Data.HasChanges();
        }
        ConfirmChanges(aMsg, aCallServer = true) {
            if (this.PageHasChanges()) {
                return this.Confirm(aMsg, aCallServer);
            }
            if (aCallServer)
                this.CallServerEvent();
            return true;
        }
        Confirm(aMsg, aCallServer = true) {
            if (!aMsg)
                aMsg = 'Are you sure?';
            if (window.confirm(aMsg)) {
                if (aCallServer)
                    this.CallServerEvent();
                return true;
            }
            return false;
        }
        Refresh() {
            this.Page.Refresh();
        }
        CallServerEvent() { }
    }
    IntraWeb.Code = Code;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Code.js.map