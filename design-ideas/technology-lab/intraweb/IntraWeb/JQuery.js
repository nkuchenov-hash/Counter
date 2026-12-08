"use strict";
var IntraWeb;
(function (IntraWeb) {
    class JqEvent extends IntraWeb.UpdateEvent {
        _EventName = null;
        constructor(aControl, aEventName) {
            super(aControl);
            this._EventName = aEventName;
        }
        Init(aName) {
            super.Init(aName);
            jQuery(this._Control.Root).on(this._EventName, (...aArgs) => { this.Call(...aArgs); });
        }
    }
    IntraWeb.JqEvent = JqEvent;
    class JqHelper {
        Control;
        _FuncName;
        _WrapInFunc = false;
        constructor(aControl, aFuncName, aWrapInFunc = false) {
            this.Control = aControl;
            aControl.StyleClass.Lock();
            this._FuncName = aFuncName;
            this._WrapInFunc = aWrapInFunc;
        }
        get JQ() {
            return jQuery(this.Control.Root);
        }
        Func(...aArgs) {
            return this.JQ[this._FuncName](...aArgs);
        }
        GetOption(aName) {
            return this.Func('option', aName);
        }
        SetOption(aName, aValue) {
            this.Func('option', aName, aValue);
        }
        Render(aParams) {
            if (this._WrapInFunc) {
                jQuery(() => {
                    this.Func(aParams);
                    const xFunc = this.Control['WhenJqReady'];
                    if (xFunc)
                        xFunc.call(this.Control);
                });
            }
            else {
                this.Func(aParams);
                const xFunc = this.Control['WhenJqReady'];
                if (xFunc)
                    xFunc.call(this.Control);
            }
        }
    }
    IntraWeb.JqHelper = JqHelper;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=JQuery.js.map