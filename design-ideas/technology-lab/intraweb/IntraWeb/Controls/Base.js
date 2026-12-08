"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class SpanControl extends IntraWeb.Control {
            _RootSpan;
            CreateRoot() { return this._RootSpan = IntraWeb.New.Span(); }
        }
        Controls.SpanControl = SpanControl;
        class DivControl extends IntraWeb.Control {
            _RootDiv;
            CreateRoot() { return this._RootDiv = IntraWeb.New.Div(); }
        }
        Controls.DivControl = DivControl;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Base.js.map