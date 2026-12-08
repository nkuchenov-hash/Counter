"use strict";
var IntraWeb;
(function (IntraWeb) {
    let CtrlInsPos;
    (function (CtrlInsPos) {
        CtrlInsPos[CtrlInsPos["Child"] = 0] = "Child";
        CtrlInsPos[CtrlInsPos["Before"] = 1] = "Before";
        CtrlInsPos[CtrlInsPos["After"] = 2] = "After";
    })(CtrlInsPos = IntraWeb.CtrlInsPos || (IntraWeb.CtrlInsPos = {}));
    class Cells {
        InternalArray = new Array();
        _MaxItems = -1;
        Layout;
        constructor(aLayout) { this.Layout = aLayout; }
        get ContainerDOM() { return this.Layout.ContainerDOM; }
        get Length() { return this.InternalArray.length; }
        Get(aIdx, aCheck = true) {
            if (aCheck && (aIdx < 0 || aIdx >= this.Length))
                throw Error('Cell index out of range.');
            return this.InternalArray[aIdx];
        }
        CellsOfControlType(aClass, aMaxCount) {
            const xResult = this.InternalArray.filter(q => q.Control instanceof aClass);
            if (aMaxCount && xResult.length > aMaxCount)
                throw Error('GetWithControlsOfType: Too many items.');
            return xResult;
        }
        *[Symbol.iterator]() {
            let i = 0;
            while (i < this.InternalArray.length) {
                yield this.InternalArray[i];
                i++;
            }
        }
        ToCell(aSrc) {
            if (aSrc === undefined || aSrc === null)
                throw Error('ToCell(aSrc) is not specified.');
            if (Atozed.TypeOf(aSrc).IsNumber) {
                return this.Get(Number(aSrc));
            }
            else if (aSrc instanceof IntraWeb.Control) {
                for (const xCell of this.InternalArray) {
                    if (xCell.Control === aSrc)
                        return xCell;
                }
                throw Error('Cannot find control.');
            }
            else if (aSrc instanceof IntraWeb.Cell) {
                return aSrc;
            }
            else {
                throw Error('ToCell(aSrc) is invalid.');
            }
            throw Error();
        }
        ToIndex(aSrc) {
            const xCell = this.ToCell(aSrc);
            return this.InternalArray.indexOf(xCell);
        }
        Add(aSrc, aPos, aAddBefore = true) {
            let xCell;
            if (aSrc instanceof IntraWeb.Cell) {
                xCell = aSrc;
            }
            else if (aSrc instanceof IntraWeb.Control) {
                if (aSrc.Cell && aSrc.Cell.constructor === this.constructor) {
                    xCell = aSrc.Cell;
                }
                else {
                    xCell = this.Layout.CreateCell(aSrc);
                }
            }
            const xCtrl = xCell.Control;
            const xLayout = this.Layout;
            if (xLayout === xCtrl)
                throw Error('A control cannot be added to itself.');
            this.Layout.CheckCanAddControl(xCtrl);
            if (this._MaxItems > 0 && this.InternalArray.length === this._MaxItems) {
                throw Error('CellList already has a maximum of ' + this._MaxItems + ' cells.');
            }
            if (xLayout.Page && !xLayout.Page._ReflectMode)
                xCell.Load(xLayout.CellDefaults);
            let xPos;
            if (this.InternalArray.length) {
                if (typeof (aPos) === 'number') {
                    xPos = aPos;
                    if (xPos >= this.InternalArray.length)
                        xPos = undefined;
                }
                else if (aPos !== undefined) {
                    xPos = this.ToIndex(aPos);
                }
            }
            if (xCell.Parent)
                throw Error('Cell already has a parent.');
            xCell.Parent = this.Layout;
            if (xPos === undefined) {
                this.InternalArray.push(xCell);
                if (!xLayout.ReflectMode)
                    this.DomAdd(xCell);
            }
            else {
                if (!aAddBefore)
                    xPos++;
                this.InternalArray.splice(xPos, 0, xCell);
                if (!xLayout.ReflectMode)
                    this.DomAdd(xCell, xPos + 1 < this.InternalArray.length ? xPos + 1 : undefined, true);
            }
            xCell.Added();
            this.Layout.Invalidate();
            return xCell;
        }
        Remove(aVal) {
            const xCell = this.ToCell(aVal);
            const xIdx = this.InternalArray.indexOf(xCell);
            xCell.Removing();
            this.InternalArray.splice(xIdx, 1);
            xCell.Parent = undefined;
            if (this.ContainerDOM)
                this.DomRemove(xCell);
            this.Layout.Invalidate();
        }
        Clear() {
            for (const xCell of this) {
                xCell.Removing();
            }
            if (this.ContainerDOM)
                this.DomClear();
            this.InternalArray.length = 0;
        }
        DomClear() {
            this.ContainerDOM.innerHTML = '';
        }
        DomAdd(aCell, aPos, aAddBefore = true) {
            aCell.Control.DoInit();
            aCell.DoInit();
            if (!this.ContainerDOM)
                return;
            if (aPos === undefined) {
                this.ContainerDOM.appendChild(aCell.Root);
            }
            else {
                let xDomRef = this.InternalArray[aPos].Root;
                if (!aAddBefore)
                    xDomRef = xDomRef.nextSibling;
                this.ContainerDOM.insertBefore(aCell.Root, xDomRef);
            }
            if (aCell.Page.DomIsComplete)
                aCell.DoAfterDomComplete();
        }
        DomRemove(aCell) {
            aCell.Root.remove();
        }
    }
    IntraWeb.Cells = Cells;
    let LayoutOrientationEnum;
    (function (LayoutOrientationEnum) {
        LayoutOrientationEnum[LayoutOrientationEnum["Ordered"] = 0] = "Ordered";
        LayoutOrientationEnum[LayoutOrientationEnum["Horizontal"] = 1] = "Horizontal";
        LayoutOrientationEnum[LayoutOrientationEnum["Vertical"] = 2] = "Vertical";
        LayoutOrientationEnum[LayoutOrientationEnum["Unordered"] = 3] = "Unordered";
    })(LayoutOrientationEnum = IntraWeb.LayoutOrientationEnum || (IntraWeb.LayoutOrientationEnum = {}));
    let Scrollbar;
    (function (Scrollbar) {
        Scrollbar[Scrollbar["Default"] = 0] = "Default";
        Scrollbar[Scrollbar["None"] = 1] = "None";
        Scrollbar[Scrollbar["Always"] = 2] = "Always";
        Scrollbar[Scrollbar["Auto"] = 3] = "Auto";
    })(Scrollbar = IntraWeb.Scrollbar || (IntraWeb.Scrollbar = {}));
    class LayoutBase extends IntraWeb.Control {
        DataSource = new IntraWeb.Props.DatasetSource(this);
        Removing() {
            for (const xCell of this.Cells)
                xCell.Removing();
            super.Removing();
        }
        CreateCell(aCtrl) { return new IntraWeb.CellNone(aCtrl); }
        CellOf(aControl) { return aControl.Cell; }
        Clear() { this.Cells.Clear(); }
        Add(aControl) { return this.Cells.Add(aControl); }
        GetIsLayout() { return true; }
        static DesignGetIcon() { return '📐'; }
        ControlNameChanged(aCtrl, aOldName, aNewName) { }
        *[Symbol.iterator]() {
            let i = 0;
            while (i < this.Cells.InternalArray.length) {
                yield this.Cells.InternalArray[i];
                i++;
            }
        }
        HasDescendant(aCtrl) {
            let xParent = aCtrl.Parent;
            while (xParent) {
                if (xParent === this)
                    return true;
                xParent = xParent.Parent;
            }
            return false;
        }
        _ContainerDOM = null;
        get ContainerDOM() { return this._ContainerDOM; }
        Cells = new Cells(this);
        CellDefaults = new Atozed.AcornDynamicObject();
        Components = new Array;
        Enabled = new Atozed.Props.Boolean(this, true);
        _ScrollOverflowDefault = 'clip';
        ScrollbarHorizontal = new Atozed.Props.Enum(this, Scrollbar);
        ScrollbarVertical = new Atozed.Props.Enum(this, Scrollbar);
        GetLayoutOrientation() { return LayoutOrientationEnum.Ordered; }
        get LayoutOrientation() { return this.GetLayoutOrientation(); }
        _DesignDropCtrl = null;
        DesignBeginDrop(aDropControl, aTargetCtrl, aTargetData, aAddBefore = true) {
            this._DesignDropCtrl = aDropControl;
            if (aTargetCtrl) {
                this.Cells.Add(aDropControl, aTargetCtrl, aAddBefore);
            }
            else {
                this.Cells.Add(aDropControl);
            }
        }
        DesignCommitDrop(aX, aY) {
            this._DesignDropCtrl = null;
            return true;
        }
        DesignCancelDrop() {
            if (!this._DesignDropCtrl)
                return;
            this.Cells.Remove(this._DesignDropCtrl);
            this._DesignDropCtrl = null;
        }
        CloneCells(aDest) {
            for (const xSrcCell of this.Cells) {
                const xDestCell = xSrcCell.CloneWithControl();
                aDest.Cells.Add(xDestCell);
                if (xSrcCell.Control.IsLayout) {
                    xSrcCell.Control.CloneCells(xDestCell.Control);
                }
            }
        }
        UpdateFromDOM() {
            super.UpdateFromDOM();
            for (const xCell of this.Cells) {
                xCell.UpdateFromDOM();
            }
        }
        RefreshCells() {
            this.Cells.DomClear();
            this.InitCellListDOM();
        }
        RepeaterCells = null;
        InitCellListDOM() {
            if (!this._ContainerDOM)
                this._ContainerDOM = this.Root;
            for (const xCell of this.Cells) {
                this.Cells.DomAdd(xCell);
            }
        }
        RefreshFromDataset() {
            this.Cells.Clear();
            const xData = this.DataSource.Reference;
            if (xData) {
                const xDS = xData.Dataset;
                for (const xRow of xDS) {
                    for (const xSrcCell of this.RepeaterCells) {
                        const xNewCell = xSrcCell.CloneWithControl();
                        this.Cells.Add(xNewCell);
                        if (xSrcCell.Control.IsLayout) {
                            xSrcCell.Control.CloneCells(xNewCell.Control);
                        }
                        xNewCell.DoInitDOM();
                        xNewCell.DefaultBindingObj = xRow.Row;
                    }
                }
            }
        }
        AfterParse() {
            super.AfterParse();
            const xData = this.DataSource.Reference;
            if (xData) {
                this.RepeaterCells = new Cells(this);
                while (this.Cells.Length) {
                    const xCell = this.Cells.Get(0);
                    this.Cells.Remove(xCell);
                    this.RepeaterCells.Add(xCell);
                }
                this.Cells.Clear();
            }
        }
        AfterInitDOM() {
            super.AfterInitDOM();
            this.InitCellListDOM();
        }
        GetObjsWithPUIDs() {
            const xResult = Array();
            this.GetPuidObjectsInternal(xResult);
            return xResult;
        }
        GetPuidObjectsInternal(aList) {
            aList.push(this);
            aList.push(...this.Components);
            for (const xCell of this.Cells) {
                aList.push(xCell);
                if (xCell.Control.IsLayout) {
                    xCell.Control.GetPuidObjectsInternal(aList);
                }
                else {
                    aList.push(xCell.Control);
                }
            }
        }
        _DatasetVersion = 0;
        Render() {
            if (this.RepeaterCells) {
                if (this._DatasetVersion != this.DataSource.Reference.Dataset.Version) {
                    this.RefreshFromDataset();
                    this._DatasetVersion = this.DataSource.Reference.Dataset.Version;
                }
            }
            super.Render();
        }
        NeedsRendered() {
            if (this.RepeaterCells)
                return this._DatasetVersion != this.DataSource.Reference.Dataset.Version;
            return this._IsDirty;
        }
        DoInitDOM() {
            for (const xCell of this.Cells) {
                xCell.DoInitDOM();
            }
            super.DoInitDOM();
        }
        DoAfterInitDOM() {
            for (const xCell of this.Cells) {
                xCell.Control.DoAfterInitDOM();
                xCell.DoAfterInitDOM();
            }
            super.DoAfterInitDOM();
        }
        DoRender() {
            super.DoRender();
            for (const xCell of this.Cells) {
                xCell.DoRender();
            }
            for (const xComp of this.Components) {
                xComp.DoRender();
            }
            const xScrollValues = [this._ScrollOverflowDefault, 'clip', 'scroll', 'auto'];
            this.Root.style.overflowX = xScrollValues[this.ScrollbarHorizontal.Value];
            this.Root.style.overflowY = xScrollValues[this.ScrollbarVertical.Value];
        }
        DoAfterRender() {
            super.DoAfterRender();
            for (const xCell of this.Cells) {
                xCell.DoAfterRender();
            }
            for (const xComp of this.Components) {
                xComp.DoAfterRender();
            }
        }
        DoAfterDomComplete() {
            for (const xCell of this.Cells) {
                xCell.DoAfterDomComplete();
            }
            super.DoAfterDomComplete();
        }
        CheckCanAddControl(aCtrl) {
            if (!this.CanAddControl(aCtrl))
                throw Error(aCtrl.ClassName + ' cannot be added to ' + this.ClassName);
        }
        CanAddControl(aCtrl) {
            return aCtrl.CanAddTo(this);
        }
        AddComponent(aComp) {
            this.Components.push(aComp);
            aComp.Page = this.Page;
        }
    }
    IntraWeb.LayoutBase = LayoutBase;
    class Layout extends LayoutBase {
    }
    IntraWeb.Layout = Layout;
    class LayoutDivBase extends LayoutBase {
        _RootDiv;
        GetLayoutOrientation() { return LayoutOrientationEnum.Horizontal; }
        CreateRoot() { return this._RootDiv = IntraWeb.New.Div(); }
    }
    IntraWeb.LayoutDivBase = LayoutDivBase;
    class LayoutSpanBase extends LayoutBase {
        _RootSpan;
        GetLayoutOrientation() { return LayoutOrientationEnum.Horizontal; }
        CreateRoot() { return this._RootSpan = IntraWeb.New.Span(); }
    }
    IntraWeb.LayoutSpanBase = LayoutSpanBase;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Layout.js.map