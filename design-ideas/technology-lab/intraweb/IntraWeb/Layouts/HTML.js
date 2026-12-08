"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellHTML extends IntraWeb.CellNone {
        }
        Controls.CellHTML = CellHTML;
        class LayoutHTML extends IntraWeb.LayoutBase {
            _RootElement;
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Horizontal; }
            GetParams() { return [this.StyleClass]; }
        }
        Controls.LayoutHTML = LayoutHTML;
        class Para extends LayoutHTML {
            CreateRoot() { return this._RootElement = IntraWeb.New.Paragraph(); }
        }
        Controls.Para = Para;
        class Div extends LayoutHTML {
            CreateRoot() { return this._RootElement = IntraWeb.New.Div(); }
        }
        Controls.Div = Div;
        class Flex extends Div {
            CreateRoot() { return this._RootElement = IntraWeb.New.DivFlex(); }
        }
        Controls.Flex = Flex;
        class Span extends LayoutHTML {
            CreateRoot() { return this._RootElement = IntraWeb.New.Span(); }
        }
        Controls.Span = Span;
        class Label extends LayoutHTML {
            CreateRoot() { return this._RootElement = IntraWeb.New.Label(); }
        }
        Controls.Label = Label;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=HTML.js.map