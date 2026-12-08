"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellXY extends IntraWeb.CellContainer {
            _Span;
            X = new IntraWeb.Props.Size(this, '0');
            Y = new IntraWeb.Props.Size(this, '0');
            get Position() {
                const xResult = new Array();
                xResult.push(this.X.Value);
                xResult.push(this.Y.Value);
                if (!this.Z.HasDefaultValue)
                    xResult.push(this.Z.Value.toString());
                return xResult.join(',');
            }
            set Position(aValue) {
                const xParts = aValue.split(',');
                if (xParts.length > 0) {
                    if (Atozed.Stringer.HasText(xParts[0])) {
                        this.X.Value = xParts[0];
                    }
                    if (xParts.length > 1 && Atozed.Stringer.HasText(xParts[1])) {
                        this.Y.Value = xParts[1];
                    }
                    if (xParts.length > 2)
                        this.Z.Value = parseInt(xParts[2], 10);
                }
            }
            CreateRoot() {
                this._Span = IntraWeb.New.Span();
                this._Span.style.position = 'absolute';
                return this._Span;
            }
            constructor(aCtrl) {
                super(aCtrl);
                this.HAlign.Value = IntraWeb.Props.HAlign.Default;
                this.HAlign.Lock();
                this.VAlign.Value = IntraWeb.Props.VAlign.Default;
                this.VAlign.Lock();
            }
            Render() {
                const xStyle = this._Span.style;
                if (this.DomChanged(this.X))
                    xStyle.left = this.X.AsString;
                if (this.DomChanged(this.Y))
                    xStyle.top = this.Y.AsString;
            }
        }
        Controls.CellXY = CellXY;
        class Fixed extends IntraWeb.LayoutDivBase {
            CreateCell(aCtrl) {
                return new CellXY(aCtrl);
            }
            DesignInit() {
                super.DesignInit();
                this.Width.Value = '100';
                this.Height.Value = '100';
            }
            DesignBeginDrop(aDropControl, aTargetCtrl, aTargetData, aAddBefore = true) {
                this._DesignDropCtrl = aDropControl;
            }
            DesignCommitDrop(aX, aY) {
                this.Cells.Add(this._DesignDropCtrl);
                const xCell = this._DesignDropCtrl.Cell;
                xCell.X.Value = aX + 'px';
                xCell.Y.Value = aY + 'px';
                this._DesignDropCtrl = null;
                return true;
            }
            DesignCancelDrop() {
                this._DesignDropCtrl = null;
            }
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Unordered; }
            InitDOM() {
                super.InitDOM();
                this.ContainerDOM.style.position = 'relative';
            }
        }
        Controls.Fixed = Fixed;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Fixed.js.map