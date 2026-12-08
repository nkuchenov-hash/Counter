"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellGrid extends IntraWeb.CellDiv {
            Col = new Atozed.Props.String(this);
            Row = new Atozed.Props.String(this);
            Render() {
                super.Render();
                const s = this._Div.style;
                s.gridColumn = this.Col.AsString;
                s.gridRow = this.Row.AsString;
                s.minHeight = '0';
                s.minWidth = '0';
            }
        }
        Controls.CellGrid = CellGrid;
        class GridLayout extends IntraWeb.LayoutBase {
            Cols = new Atozed.Props.String(this);
            Rows = new Atozed.Props.String(this);
            Gap = new IntraWeb.Props.Size(this);
            _RootDiv;
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Unordered; }
            static DesignGetIcon() { return '⊞ '; }
            CreateRoot() {
                this._RootDiv = IntraWeb.New.Div();
                this._RootDiv.style.display = 'grid';
                return this._RootDiv;
            }
            CreateCell(aCtrl) {
                return new CellGrid(aCtrl);
            }
            Render() {
                super.Render();
                this.Root.style.gridTemplateColumns = this.Cols.AsString;
                this.Root.style.gridTemplateRows = this.Rows.AsString;
                this.Root.style.gap = this.Gap.AsString;
            }
        }
        Controls.GridLayout = GridLayout;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=GridLayout.js.map