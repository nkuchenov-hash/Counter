"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Cell extends IntraWeb.Renderer {
        Control;
        get Layout() { return this._Parent; }
        GetIsCell() { return true; }
        GetIsCellNone() { return false; }
        get IsCellNone() { return this.GetIsCellNone(); }
        constructor(aCtrl) {
            super();
            this.Control = aCtrl;
            aCtrl.Parent = this;
        }
        Added() { }
        Removing() { this.Control.Removing(); }
        CollapseFont() {
            this.Root.style.fontSize = '0';
        }
        DoInitDOM() {
            this.Control.DoInitDOM();
            super.DoInitDOM();
        }
        DoAfterDomComplete() {
            this.Control.DoAfterDomComplete();
            super.DoAfterDomComplete();
        }
        DoAfterRender() {
            this.Control.DoAfterRender();
            super.DoAfterRender();
        }
        Clone(aCtrl) {
            const xCtor = Object.getPrototypeOf(this).constructor;
            const xCell = new xCtor(aCtrl);
            this.CopyTo(xCell);
            return xCell;
        }
        CloneWithControl() {
            const xCtrl = this.Control.Clone();
            return this.Clone(xCtrl);
        }
        SetParent(aVal) {
            let xLayout;
            if (aVal) {
                if (!aVal.IsLayout)
                    throw Error('Cell parents must be a Layout.');
                xLayout = aVal;
                if (xLayout.IsPage) {
                    this.Page = xLayout;
                }
                else {
                    this.Page = xLayout.Page;
                }
            }
            else {
                this.Page = null;
            }
            super.SetParent(xLayout);
            if (this.Control)
                this.Control.Page = this.Page;
        }
        DoRender() {
            this.Control.DoRender();
            super.DoRender();
        }
        UpdateFromDOM() {
            super.UpdateFromDOM();
            this.Control.UpdateFromDOM();
        }
    }
    IntraWeb.Cell = Cell;
    class CellNone extends Cell {
        CreateRoot() { return this.Control.Root; }
        CollapseFont() { }
        GetIsCellNone() { return true; }
        Render() { }
    }
    IntraWeb.CellNone = CellNone;
    class CellContainer extends Cell {
        HAlign = new IntraWeb.Props.HAlignProp(this);
        VAlign = new IntraWeb.Props.VAlignProp(this);
        _ControlContainer = null;
        AfterInitDOM() {
            this.AddControlDOM();
        }
        AddControlDOM() {
            if (!this._ControlContainer)
                this._ControlContainer = this.Root;
            this._ControlContainer.appendChild(this.Control.Root);
        }
        static _DebugColor = 0;
        Render() {
            super.Render();
            const x = this.Root;
            const s = x.style;
            s.textAlign = this.HAlign.Tag;
            s.verticalAlign = this.VAlign.Tag;
            if (this.Layout.Page.Debug.CellBorders.Value) {
                const xColors = ['red', 'green', 'blue', 'yellow', 'orange', 'magenta', 'cyan'];
                const xColor = xColors[CellContainer._DebugColor % xColors.length];
                CellContainer._DebugColor++;
                s.boxShadow = '0 0 0 1px ' + xColor;
            }
        }
    }
    IntraWeb.CellContainer = CellContainer;
    class CellDiv extends CellContainer {
        _Div = null;
        CreateRoot() { return this._Div = IntraWeb.New.Div(); }
    }
    IntraWeb.CellDiv = CellDiv;
    class CellSpan extends CellContainer {
        _DomSpan = null;
        CreateRoot() { return this._DomSpan = IntraWeb.New.Span(); }
    }
    IntraWeb.CellSpan = CellSpan;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Cell.js.map