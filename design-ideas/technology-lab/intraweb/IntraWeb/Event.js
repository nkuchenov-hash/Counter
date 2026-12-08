"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Event extends Atozed.Props.Event {
        _Control;
        _CodeEventName = null;
        AfterAttachedEvents() { }
        _CallFunc;
        constructor(aControl) {
            super(aControl);
            this._Control = aControl;
        }
        CallInner(aArgs) {
            const xPage = this._Control.Page;
            if (xPage.Code) {
                const xCtrlName = this.GetPrefixName();
                if (xCtrlName) {
                    const xCodeEvent = xPage.Code['When' + xCtrlName + this._CodeEventName];
                    if (xCodeEvent) {
                        xPage.Code.EventSender = this._Control;
                        const xResult = xCodeEvent.apply(xPage.Code, aArgs);
                        if (xResult === undefined)
                            return null;
                        return xResult;
                    }
                }
            }
            return undefined;
        }
        Init(aName) {
            if (this._CodeEventName)
                return;
            if (!aName.startsWith('When'))
                throw Error('Events must have When prefix: ' + aName);
            this._CodeEventName = aName.slice(4);
        }
        Call(...aArgs) {
            let xResult = super.Call(...aArgs);
            if (xResult !== undefined)
                return xResult;
            const xFunc = (aArgs) => { return this.CallInner(aArgs); };
            xResult = xFunc(aArgs);
            return xResult;
        }
        static CreateHook(aControl, aEventName) {
            const xEvent = new DomEvent(aControl, aEventName);
            xEvent.Init('');
            const xFunc = (...aArgs) => { xEvent.Call(aArgs); };
            return xFunc;
        }
    }
    IntraWeb.Event = Event;
    class PageEvent extends Event {
        GetPrefixName() { return 'Page'; }
    }
    IntraWeb.PageEvent = PageEvent;
    class ControlEvent extends Event {
        GetPrefixName() { return this._Control.Name.Value; }
    }
    IntraWeb.ControlEvent = ControlEvent;
    class UpdateEvent extends ControlEvent {
        AfterAttachedEvents() {
            this._Control.Page.WhenUpdate.Call();
        }
        Call(...aArgs) {
            const xPage = this._Control.Page;
            xPage.Invalidate();
            xPage.UpdateFromDOM();
            super.Call(...aArgs);
            xPage.DoRender();
        }
        CallInner(aArgs) {
            const xPage = this._Control.Page;
            let xExecServerEvent = () => { };
            const xServerURI = xPage.Server.CallbackURI.Value.trim();
            if (xServerURI)
                xExecServerEvent = () => {
                    xPage.ExecuteServerEvent(this._Control, this._CodeEventName, aArgs);
                };
            let xEventCalled;
            xPage.Code.CallServerEvent = xExecServerEvent;
            try {
                xEventCalled = super.CallInner(aArgs);
            }
            finally {
                xPage.Code.CallServerEvent = null;
            }
            if (!xEventCalled)
                xExecServerEvent();
            return true;
        }
    }
    IntraWeb.UpdateEvent = UpdateEvent;
    class DomEvent extends UpdateEvent {
        _DomEventName = null;
        _ChainedFunc;
        constructor(aControl, aDomEventName, aChainedFunc) {
            super(aControl);
            this._DomEventName = aDomEventName;
            this._ChainedFunc = aChainedFunc;
        }
        Init(aName) {
            super.Init(aName);
            if (!IntraWeb.DesignerIsActive) {
                this._Control.Root.addEventListener(this._DomEventName, (...aArgs) => {
                    this.Call(...aArgs);
                    if (this._ChainedFunc)
                        this._ChainedFunc(...aArgs);
                });
            }
        }
    }
    IntraWeb.DomEvent = DomEvent;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Event.js.map