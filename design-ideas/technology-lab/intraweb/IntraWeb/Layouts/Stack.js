"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellStack extends IntraWeb.CellContainer {
            CreateRoot() {
                const xLayout = this.Layout;
                xLayout.Orientation.Lock();
                if (xLayout.Orientation.Value === IntraWeb.Props.Orientation.Vertical) {
                    const xRow = IntraWeb.New.Div();
                    xRow.style.display = 'table-row';
                    this._ControlContainer = IntraWeb.New.Div(xRow);
                    this._ControlContainer.style.display = 'table-cell';
                    return xRow;
                }
                else {
                    const xDiv = IntraWeb.New.Div();
                    xDiv.style.display = 'table-cell';
                    return xDiv;
                }
            }
            Render() {
                super.Render();
                let xTag = this.VAlign.Tag;
                if (this.VAlign.Value === IntraWeb.Props.VAlign.Default)
                    xTag = 'top';
                this._ControlContainer.style.verticalAlign = xTag;
            }
        }
        Controls.CellStack = CellStack;
        class Stack extends IntraWeb.LayoutBase {
            Orientation = new IntraWeb.Props.OrientationProp(this);
            GetLayoutOrientation() { return this.Orientation.AsLayoutOrientation(); }
            _Table = null;
            CreateRoot() {
                this._Table = IntraWeb.New.Div();
                this._Table.style.display = 'inline-table';
                this._Table.style.borderCollapse = 'collapse';
                return this._Table;
            }
            CreateCell(aCtrl) { return new CellStack(aCtrl); }
            GetParams() { return [this.Orientation]; }
            InitCellListDOM() {
                if (this.Orientation.Value === IntraWeb.Props.Orientation.Vertical) {
                    this._Table.innerHTML = '';
                    this._ContainerDOM = this._Table;
                }
                else {
                    this._ContainerDOM = IntraWeb.New.Div(this._Table);
                    this._ContainerDOM.style.display = 'table-row';
                }
                super.InitCellListDOM();
            }
            Render() {
                if (this.DomChanged(this.Orientation))
                    this.RefreshCells();
                super.Render();
            }
        }
        Controls.Stack = Stack;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Stack.js.map