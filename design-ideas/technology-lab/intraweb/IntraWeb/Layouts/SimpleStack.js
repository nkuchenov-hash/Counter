"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellSimpleStack extends IntraWeb.CellDiv {
            GetDefaultVisibility() {
                const xIsHoriz = this.Layout.Orientation.Value === IntraWeb.Props.Orientation.Horizontal;
                return xIsHoriz ? 'inline-block' : null;
            }
        }
        Controls.CellSimpleStack = CellSimpleStack;
        class SimpleStack extends IntraWeb.LayoutDivBase {
            Orientation = new IntraWeb.Props.OrientationProp(this);
            GetLayoutOrientation() { return this.Orientation.AsLayoutOrientation(); }
            CreateCell(aCtrl) { return new CellSimpleStack(aCtrl); }
            GetParams() { return [this.Orientation]; }
            static DesignGetIcon() { return '⊟ '; }
            DoRender() {
                super.DoRender();
                const xIsHoriz = this.Orientation.Value === IntraWeb.Props.Orientation.Horizontal;
                if (!this.Root.style.verticalAlign)
                    this.Root.style.verticalAlign = xIsHoriz ? 'top' : null;
            }
        }
        Controls.SimpleStack = SimpleStack;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=SimpleStack.js.map