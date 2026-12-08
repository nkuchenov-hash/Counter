"use strict";
var IntraWeb;
(function (IntraWeb) {
    let Cursor;
    (function (Cursor) {
        Cursor[Cursor["Auto"] = 0] = "Auto";
        Cursor[Cursor["Default"] = 1] = "Default";
        Cursor[Cursor["None"] = 2] = "None";
        Cursor[Cursor["Pointer"] = 3] = "Pointer";
        Cursor[Cursor["ContextMenu"] = 4] = "ContextMenu";
        Cursor[Cursor["Help"] = 5] = "Help";
        Cursor[Cursor["Text"] = 6] = "Text";
        Cursor[Cursor["VerticalText"] = 7] = "VerticalText";
        Cursor[Cursor["Move"] = 8] = "Move";
        Cursor[Cursor["Grab"] = 9] = "Grab";
        Cursor[Cursor["Grabbing"] = 10] = "Grabbing";
        Cursor[Cursor["NoDrop"] = 11] = "NoDrop";
        Cursor[Cursor["NotAllowed"] = 12] = "NotAllowed";
        Cursor[Cursor["EwResize"] = 13] = "EwResize";
        Cursor[Cursor["NsResize"] = 14] = "NsResize";
        Cursor[Cursor["NeswResize"] = 15] = "NeswResize";
        Cursor[Cursor["NwseResize"] = 16] = "NwseResize";
        Cursor[Cursor["ColResize"] = 17] = "ColResize";
        Cursor[Cursor["RowResize"] = 18] = "RowResize";
        Cursor[Cursor["AllScroll"] = 19] = "AllScroll";
        Cursor[Cursor["ZoomIn"] = 20] = "ZoomIn";
        Cursor[Cursor["ZoomOut"] = 21] = "ZoomOut";
        Cursor[Cursor["Wait"] = 22] = "Wait";
        Cursor[Cursor["Progress"] = 23] = "Progress";
    })(Cursor = IntraWeb.Cursor || (IntraWeb.Cursor = {}));
    class CursorProp extends Atozed.Props.Enum {
        constructor(aObj) {
            super(aObj, Cursor, Cursor.Auto, ['auto', 'default', 'none', 'pointer', 'context-menu', 'help', 'text', 'vertical-text', 'move', 'grab', 'grabbing', 'no-drop', 'not-allowed', 'ew-resize', 'ns-resize', 'nesw-resize', 'nwse-resize', 'col-resize', 'row-resize', 'all-scroll', 'zoom-in', 'zoom-out', 'wait', 'progress']);
        }
    }
    IntraWeb.CursorProp = CursorProp;
    class Renderer extends IntraWeb.NamedObject {
        ReflectMode = false;
        Class = new Atozed.Props.String(this);
        ClientEvents = new IntraWeb.ObjectWithDynamicProps();
        Cursor = new CursorProp(this);
        Height = new IntraWeb.Props.Size(this, this.GetDefaultHeight());
        GetDefaultHeight() { return ''; }
        ServerEvents = new Atozed.Props.StringArray(this);
        Width = new IntraWeb.Props.Size(this, this.GetDefaultWidth());
        GetDefaultWidth() { return ''; }
        Z = new Atozed.Props.Int(this, -1);
        Border = new IntraWeb.Border();
        Font = new IntraWeb.Font();
        Margin = new IntraWeb.Props.SizeQuad(this);
        Padding = new IntraWeb.Props.SizeQuad(this);
        Style = new Atozed.Props.String(this);
        StyleClass = new IntraWeb.Props.Style(this);
        TextDecoration = new IntraWeb.TextDecoration();
        Collapsed = new Atozed.Props.Boolean(this);
        Visible = new Atozed.Props.Boolean(this, true);
        Show() {
            this.Collapsed.Value = false;
            this.Visible.Value = true;
        }
        Hide() { this.Visible.Value = false; }
        Collapse() { this.Collapsed.Value = true; }
        GetDefaultVisibility() { return this._DefaultDisplay; }
        ;
        GetIsCell() { return false; }
        get IsCell() { return this.GetIsCell(); }
        GetIsControl() { return false; }
        get IsControl() { return this.GetIsControl(); }
        GetIsComponent() { return false; }
        get IsComponent() { return this.GetIsComponent(); }
        GetIsLayout() { return false; }
        get IsLayout() { return this.GetIsLayout(); }
        GetIsPage() { return false; }
        get IsPage() { return this.GetIsPage(); }
        IsParsing = false;
        DefaultBindingObj;
        SetAttribute(aName, aProp, aElem) {
            if (!this.DomChanged(aProp))
                return;
            this._Root.removeAttribute(aName);
            if (aProp && aProp.Value)
                this._Root.setAttribute(aName, aProp.Value);
        }
        AfterParse() {
            super.AfterParse();
            this.IsParsing = false;
        }
        GetPropNames() {
            const xResult = new Array();
            for (const xKey in this) {
                if (this[xKey] instanceof Atozed.Props.Property) {
                    xResult.push(xKey);
                }
            }
            return xResult.sort();
        }
        GetEventNames() {
            const xResult = new Array();
            for (const xKey in this) {
                if (this[xKey] instanceof IntraWeb.UpdateEvent && !xKey.startsWith('_')) {
                    xResult.push(xKey);
                }
            }
            return xResult.sort();
        }
        SetPage(aValue) {
            super.SetPage(aValue);
            for (const xName in this) {
                const xProp = this[xName];
                if (xProp instanceof IntraWeb.PropObject)
                    xProp.Page = aValue;
            }
        }
        static SizeToDom(aSize, aDefaultSuffix = 'pt') {
            if (!aSize)
                return null;
            aSize = aSize.trim();
            let xVal = parseInt(aSize.slice(-1), 10);
            if (Number.isNaN(xVal))
                return aSize;
            xVal = parseFloat(aSize);
            if (Number.isNaN(xVal))
                return aSize;
            return xVal.toString() + aDefaultSuffix;
        }
        Background = new IntraWeb.Background();
        Color = new IntraWeb.Props.Color(this);
        AfterDomComplete() {
        }
        QueueFunc(aFunc, aWait = 0) {
            if (aWait) {
                setTimeout(() => { aFunc.call(this); }, aWait);
            }
            else {
                queueMicrotask(() => { aFunc.call(this); });
            }
        }
        PropertyChanged(aProp, aServer = true) {
            super.PropertyChanged(aProp, aServer);
            if (this.Page)
                this.Page.WhenPropertyChanged.Call(aProp);
            this.Invalidate();
        }
        AddInternalEvent(aElem, aHtmlEventName, aLocalEvent) {
            if (!aElem)
                aElem = this.Root;
            const xCode = async (a) => { aLocalEvent.call(this, a); };
            aElem.addEventListener(aHtmlEventName, xCode);
        }
        _IsDirty = true;
        get IsDirty() { return this._IsDirty; }
        Invalidate() {
            this._IsDirty = true;
            if (this.Page)
                this.Page.Invalidate();
        }
        NeedsRendered() { return this._IsDirty; }
        _Rendering = false;
        DoRender() {
            if (this._Rendering)
                throw Error('Rendering cannot occur while another render is in process.');
            this._Rendering = true;
            try {
                for (const xPropName in this) {
                    const xList = this[xPropName];
                    if (xList instanceof IntraWeb.NamedObjectArray) {
                        for (const xItem of xList) {
                            xItem.BeforeParentRenders();
                        }
                    }
                }
                this.DoInit();
                this.DoUpdateFromData();
                if (this.NeedsRendered())
                    this.Render();
            }
            finally {
                this._Rendering = false;
            }
        }
        AfterRender() {
            if (this.Style.HasText)
                this.Root.style.cssText += this.Style.AsString;
            if (this.StyleClass.HasText)
                this.AddDomClass(this.StyleClass.Value);
        }
        DoAfterRender() {
            if (!this.NeedsRendered())
                return;
            this.AfterRender();
            this._IsDirty = false;
        }
        _DomClasses = new Array();
        AddDomClass(...aClasses) {
            const xClasses = new Array();
            for (const xClass of aClasses) {
                const xNewClasses = xClass.trim()
                    .split(' ')
                    .filter((q) => q);
                xClasses.push(...xNewClasses);
                this._DomClasses.push(...xNewClasses);
            }
            if (xClasses.length) {
                this._Root.classList.add(...xClasses);
            }
        }
        Render() {
            const xElem = this.Root;
            xElem.removeAttribute('style');
            const s = xElem.style;
            const xNameChanged = this.DomChanged(this.Name);
            let xIdx = 0;
            if (xNameChanged) {
                xElem.removeAttribute('id');
                if (this.Name.HasText) {
                    let xName = this.Name.Value;
                    if (xIdx)
                        xName += xIdx;
                    xElem.id = xName;
                }
                xIdx++;
            }
            const xDisplay = (this.Collapsed.Value) ? 'none' : this.GetDefaultVisibility();
            s.display = xDisplay;
            s.visibility = this.Visible.Value ? '' : 'hidden';
            if (this.Class.Value)
                xElem.className = this.Class.AsString;
            s.width = this.Width.AsString;
            s.height = this.Height.AsString;
            if (this.Z.Value > -1)
                s.zIndex = this.Z.toString();
            s.backgroundColor = this.Background.Color.Output();
            s.color = this.Color.Output();
            if (this.Cursor.Value !== Cursor.Auto)
                s.cursor = this.Cursor.Tag;
            s.borderColor = this.Border.Color.Output();
            s.borderWidth = this.Border.Size.AsString;
            s.borderStyle = this.Border.Style.AsString;
            s.margin = this.Margin.AsString;
            s.padding = this.Padding.AsString;
            s.boxSizing = 'border-box';
            if (this.Font.Size.HasText)
                s.fontSize = this.Font.Size.AsString;
            if (this.Font.Weight.HasText) {
                s.fontWeight = this.Font.Weight.AsString;
            }
            else if (this.Font.Bold.Value) {
                s.fontWeight = 'bold';
            }
            if (this.TextDecoration.Decoration.HasText) {
                s.textDecoration = this.TextDecoration.Decoration.AsString;
            }
            for (const xClass of this._DomClasses) {
                xElem.classList.remove(xClass);
            }
            this._DomClasses = new Array();
        }
        get DomIsComplete() { return this.AfterDomComplete === undefined; }
        DoAfterDomComplete() {
            if (!this.AfterDomComplete)
                return;
            this.AfterDomComplete();
            this.AfterDomComplete = undefined;
        }
        UpdateFromDOM() { }
        _Parent = null;
        get Parent() { return this._Parent; }
        set Parent(aParent) { this.SetParent(aParent); }
        SetParent(aParent) { this._Parent = aParent; }
        get ActualSize() {
            const xCompStyle = getComputedStyle(this._Root);
            const xResult = new IntraWeb.ActualSize();
            xResult.TotalWidth = Number.parseFloat(xCompStyle.width) + Number.parseFloat(xCompStyle.marginLeft) + Number.parseFloat(xCompStyle.marginRight);
            xResult.TotalHeight = Number.parseFloat(xCompStyle.height) + Number.parseFloat(xCompStyle.marginTop) + Number.parseFloat(xCompStyle.marginBottom);
            return xResult;
        }
        ScrollIntoView() {
            this.Root.scrollIntoView({ behavior: 'smooth', block: 'nearest', inline: 'nearest' });
        }
        _Root;
        get Root() {
            this.CheckInitDone();
            return this._Root;
        }
        SetRoot(aElement) {
            if (this._Root)
                throw Error('DOM Root is already initialized.');
            if (aElement) {
                this._Root = aElement;
                if (this instanceof IntraWeb.CellNone === false) {
                    let xTag = this.ClassName;
                    if (this.Name.HasText)
                        xTag += ':' + this.Name.Value;
                    this._Root.dataset.iw = xTag;
                }
            }
            else {
                this._Root = null;
            }
        }
        get InitDone() { return this._Root !== undefined; }
        CheckInitDone() {
            if (!this.InitDone)
                throw Error('DOM Root is not initialized.');
        }
        DoInit() {
            this.DoInitDOM();
            this.DoAfterInitDOM();
        }
        _DefaultDisplay = '';
        InitDOM() {
            this.SetRoot(this.CreateRoot());
            this._DefaultDisplay = this._Root.style.display;
        }
        DoInitDOM() {
            if (!this.InitDOM)
                return;
            this.InitDOM();
            this.CheckInitDone();
            this.InitDOM = null;
        }
        AfterInitDOM() { }
        DoAfterInitDOM() {
            if (!this.AfterInitDOM)
                return;
            this.AfterInitDOM();
            this.AfterInitDOM = null;
        }
    }
    IntraWeb.Renderer = Renderer;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Renderer.js.map