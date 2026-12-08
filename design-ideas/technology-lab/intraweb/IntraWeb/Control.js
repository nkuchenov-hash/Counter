"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Control extends IntraWeb.Renderer {
        Title = new Atozed.Props.String(this);
        GetIsControl() { return true; }
        static GetControlList(aLayoutsOnly = false, aNS = IntraWeb.Controls) {
            let xBase = aLayoutsOnly ? IntraWeb.LayoutBase : IntraWeb.Control;
            const xResult = IntraWeb.ObjectWithProps.ClassNamesForNS(aNS, xBase, false);
            return xResult.sort();
        }
        DisableFocus(aElement) {
            aElement.addEventListener('focus', e => {
                e.preventDefault();
                aElement.blur();
            });
        }
        DisableClick(aElement) {
            aElement.addEventListener('click', e => { e.preventDefault(); });
        }
        static LoadAllLoadables() {
            const xLoadables = JSON.parse(IntraWeb.URL.Get('~IWLib/Loadable/Loadables.json'));
            for (const xLib of xLoadables.Libraries) {
                IntraWeb.Control.EnsureLoadableIsLoaded(xLib.Name, false);
            }
        }
        get IwmlClassName() {
            const xDefinition = Atozed.ObjUtil.GetJsClass(this);
            const xNS = xDefinition.prototype._IwmlPrefix;
            return xNS ? xNS + this.ClassName : this.ClassName;
        }
        Enabled = new Atozed.Props.Boolean(this, true);
        Tag = new Atozed.Props.String(this);
        get Cell() { return this._Parent; }
        CanAddTo(aLayout) { return true; }
        DesignInit() { }
        _DesignSelected = false;
        DesignSelect(aSelect) { this._DesignSelected = aSelect; }
        static DesignGetIcon() { return '🧩'; }
        Removing() { }
        static NewByName(aClassName, aReflectMode = false, aAltPath = '') {
            let xClass;
            let xNS = IntraWeb.Controls;
            const xParts = Atozed.Stringer.TwoSplit(aClassName, '.');
            if (xParts.length === 1) {
                xClass = Atozed.ObjUtil.FindClass(aClassName, xNS, false);
            }
            else {
                const xLibPrefix = xParts[0];
                Control.EnsureLoadableIsLoaded(xLibPrefix, !aReflectMode, aAltPath);
                xNS = xNS[xLibPrefix];
                aClassName = xParts[1];
                xClass = Atozed.ObjUtil.FindClass(aClassName, xNS, false);
            }
            if (!xClass)
                throw Error('Control not loaded or cannot be found: ' + aClassName);
            const xResult = new xClass;
            xResult.ReflectMode = aReflectMode;
            return xResult;
        }
        Clone() {
            const xCtor = Object.getPrototypeOf(this).constructor;
            const xResult = new xCtor();
            this.CopyTo(xResult);
            return xResult;
        }
        static GetLoadedLoadableNamespaces() {
            const xResult = new Array();
            const xKeys = Object.keys(IntraWeb.Controls);
            for (const xKey of xKeys) {
                const xObj = IntraWeb.Controls[xKey];
                if (xObj.constructor.name === 'Object' && xObj.RuntimeInit) {
                    xResult.push(xKey);
                }
            }
            return xResult;
        }
        static LoadLibraryHook;
        static EnsureLoadableIsLoaded(aName, aInitRuntime = true, aAltPath = '') {
            const xControlsNS = IntraWeb.Controls;
            let xNS = xControlsNS[aName];
            if (!xNS) {
                if (Control.LoadLibraryHook) {
                    Control.LoadLibraryHook(aName);
                }
                else {
                    let xLoadableURL = IntraWeb.URL.ExpansionPaths.IWLib + 'IntraWeb' + aName + '.js';
                    if (!IntraWeb.Boot.MegaLoad) {
                        xLoadableURL = IntraWeb.URL.ExpansionPaths.IWLib + 'Loadable/' + aName + '.js';
                    }
                    if (!IntraWeb.Loader.LoadJS('', xLoadableURL, false, true)) {
                        if (!aAltPath)
                            throw Error('Library ' + aName + ' cannot be found.');
                        if (!IntraWeb.Loader.LoadJS('', aAltPath + aName + '.js', false, true)) {
                            throw Error('Library ' + aName + ' cannot be found.');
                        }
                    }
                }
                xNS = xControlsNS[aName];
                if (!xNS)
                    throw Error('Unable to find namespace for ' + aName + '.');
            }
            this.InitNamespace(aName, aInitRuntime);
        }
        static RuntimeInitNamespace(aPrefix) {
            const xNS = IntraWeb.Controls[aPrefix];
            if (xNS.RuntimeInit) {
                xNS.RuntimeInit();
                xNS.RuntimeInit = undefined;
            }
        }
        static InitNamespace(aPrefix, aInitRuntime) {
            let xNS = IntraWeb.Controls;
            if (aPrefix)
                xNS = xNS[aPrefix];
            if (xNS._Initialized)
                return;
            xNS._Initialized = true;
            if (aInitRuntime)
                this.RuntimeInitNamespace(aPrefix);
            for (const xName in xNS) {
                const xClass = xNS[xName];
                if (Atozed.ObjUtil.InheritsFrom(xClass, IntraWeb.NamedObject)) {
                    xClass.prototype._IwmlPrefix = aPrefix;
                }
            }
            const xArrayNS = xNS.ArrayItems;
            if (xArrayNS) {
                for (const xNS1Name in xArrayNS) {
                    const xNS1 = xArrayNS[xNS1Name];
                    for (const xName in xNS1) {
                        const xClass = xNS1[xName];
                        if (Atozed.ObjUtil.InheritsFrom(xClass, IntraWeb.NamedObjectArray) || Atozed.ObjUtil.InheritsFrom(xClass, IntraWeb.NamedArrayItem)) {
                            xClass.prototype._IwmlPrefix = aPrefix;
                            xClass.prototype._ArrayNamespace = xNS1;
                            xClass.prototype._ArrayPrefix = xNS1Name;
                        }
                    }
                }
            }
        }
        _LastEnabledState = true;
        GetEnabledState(aBoundProp) {
            if (aBoundProp && aBoundProp.Binding && !aBoundProp.Binding.IsUsable()) {
                return false;
            }
            return this.Enabled.Value && this.Page.Enabled.Value && this.Cell.Layout.GetEnabledState();
        }
        AfterInitDOM() {
            super.AfterInitDOM();
            this.InitEvents();
        }
        InitEvents() {
            for (const xPropName in this) {
                const xProp = this[xPropName];
                if (xProp instanceof IntraWeb.Event) {
                    xProp.Init(xPropName);
                }
            }
        }
        NeedsRendered() {
            if (super.NeedsRendered())
                return true;
            return this._LastEnabledState !== this.GetEnabledState();
        }
        SetHint(aElem, aHint) {
            if (aHint)
                aElem.title = aHint;
        }
        SetPage(aPage) {
            if (this._Page !== aPage) {
                if (aPage) {
                    if (this.Name.HasText)
                        aPage.AddObjName(this.Name.Value, this);
                }
                else if (this.Page) {
                    this.Page.RemoveObjName(this.Name.Value);
                }
            }
            super.SetPage(aPage);
        }
        SetParent(aVal) {
            if (aVal) {
                if (aVal.IsCell) {
                    if (aVal.Control !== this)
                        throw Error('Control.Cell must match Cell.Control.');
                }
                else {
                    throw Error('Control parents must be a Cell.');
                }
            }
            super.SetParent(aVal);
            if (aVal) {
                const xCell = aVal;
                this.Page = xCell.Page;
            }
            else {
                this.Page = undefined;
            }
        }
        Focus() {
            this.Root.focus();
        }
        Render() {
            super.Render();
            this._LastEnabledState = this.GetEnabledState();
            this.SetAttribute('title', this.Title, this.Root);
        }
    }
    IntraWeb.Control = Control;
    class Component extends Control {
        CreateRoot() { return null; }
        GetIsComponent() { return true; }
        SetParent(aVal) {
            throw Error('Components cannot have parents.');
        }
        GetEnabledState(aBoundProp) {
            if (aBoundProp && aBoundProp.Binding && !aBoundProp.Binding.IsUsable()) {
                return false;
            }
            return this.Enabled.Value;
        }
    }
    IntraWeb.Component = Component;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Control.js.map