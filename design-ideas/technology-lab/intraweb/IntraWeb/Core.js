"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        const _Dummy = 22;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
(function (IntraWeb) {
    class ObjectWithDynamicProps {
    }
    IntraWeb.ObjectWithDynamicProps = ObjectWithDynamicProps;
    class ObjectWithProps extends Atozed.AZObject {
        GetParams() { return []; }
        SetParam(aValue) {
            const xParams = this.GetParams();
            if (!xParams.length)
                throw Error('Class ' + this.ClassName + ' does not suport parameters: ' + aValue);
            if (xParams.length === 1) {
                if (xParams[0] instanceof Atozed.Props.StringArray) {
                    aValue = aValue.replace('|/g', '\r\n');
                }
                this.SetStreamValue(xParams[0], aValue);
            }
            else {
                const xValues = aValue.split('|');
                for (let i = 0; i < xValues.length && i < xParams.length; i++) {
                    if (xValues[i].length) {
                        this.SetStreamValue(xParams[i], xValues[i]);
                    }
                }
            }
        }
        SetStreamValue(aProp, aValue) {
            if (this.Page._ReflectMode)
                aProp.Binding = undefined;
            aProp.SetStreamValue(aValue);
        }
        DoUpdateFromData() {
            super.DoUpdateFromData();
            for (const xPropName in this) {
                const xProp = this[xPropName];
                if (xProp instanceof IntraWeb.PropObject) {
                    xProp.DoUpdateFromData();
                }
            }
        }
        CopyTo(aDest) {
            super.CopyTo(aDest);
            for (const xName in this) {
                const xProp = this[xName];
                if (xProp instanceof PropObject) {
                    xProp.CopyTo(aDest[xName]);
                }
            }
        }
        _PUID = 0;
        get PUID() { return this._PUID; }
        set PUID(aValue) {
            if (this.Page && this.PUID)
                delete this.Page.ControlsByPUID[this.PUID];
            this._PUID = aValue;
            if (this.Page && aValue)
                this.Page.ControlsByPUID[aValue] = this;
        }
        _PropChangesDomInitted = false;
        _Page;
        GetPage() { return this._Page; }
        get Page() { return this.GetPage(); }
        set Page(aValue) { this.SetPage(aValue); }
        SetPage(aPage) {
            if (this.Page === aPage)
                return;
            if (this.Page && this.PUID) {
                delete this.Page.ControlsByPUID[this.PUID];
                this._PUID = 0;
            }
            this._Page = aPage;
            if (aPage) {
                if (!this.PUID)
                    this.PUID = this._Page.NewPUID();
                aPage.ControlsByPUID[this.PUID] = this;
                if (!this._PropChangesDomInitted) {
                    this._PropChangesDomInitted = true;
                    for (const xPropName in this) {
                        if (!xPropName.startsWith('_')) {
                            const xProp = this[xPropName];
                            if (xProp instanceof Atozed.Props.Property) {
                                this._PropChangesDom.push(xProp);
                            }
                        }
                    }
                }
            }
        }
        _PropChangesDom = new Array;
        _PropChangesServer = new Array;
        PropertyChanged(aProp, aServer = true) {
            super.PropertyChanged(aProp, aServer);
            if (aProp.Name === 'ServerEvents')
                return;
            if (this._PropChangesDom.indexOf(aProp) < 0)
                this._PropChangesDom.push(aProp);
            if (aServer && this.PUID > 0 && this._PropChangesServer.indexOf(aProp) < 0)
                this._PropChangesServer.push(aProp);
        }
        DomChanged(...aProps) {
            let xResult = false;
            for (const xProp of aProps) {
                const i = this._PropChangesDom.indexOf(xProp);
                if (i > -1) {
                    this._PropChangesDom.splice(i, 1);
                    xResult = true;
                }
            }
            return xResult;
        }
        ClearServerChanges() {
            this._PropChangesServer.length = 0;
        }
        GetServerUpdateObj() {
            if (!this._PropChangesServer.length)
                return null;
            const xResult = {};
            for (const xProp of this._PropChangesServer) {
                if (xProp instanceof Atozed.Props.StringArray) {
                    xResult[xProp.Name] = xProp.Value;
                }
                else {
                    xResult[xProp.Name] = xProp.Value;
                }
            }
            this.ClearServerChanges();
            return xResult;
        }
        AfterParse() { }
        static ClassNamesForNS(aNS, aBaseClass, aIncludeBaseClass = true, aTopClass) {
            let xClassNames = Object.keys(aNS);
            if (aBaseClass) {
                if (aIncludeBaseClass) {
                    xClassNames = xClassNames.filter(q => Atozed.ObjUtil.InheritsFromOrIs(aNS[q], aBaseClass));
                }
                else {
                    xClassNames = xClassNames.filter(q => Atozed.ObjUtil.InheritsFrom(aNS[q], aBaseClass));
                }
            }
            if (aTopClass)
                xClassNames = xClassNames.filter(q => !Atozed.ObjUtil.InheritsFromOrIs(aNS[q], aTopClass));
            return xClassNames;
        }
        static InstancesForNS(aNS, aBaseClass, aIncludeBaseClass = true, aTopClass) {
            const xClasses = this.ClassNamesForNS(aNS, aBaseClass, aIncludeBaseClass, aTopClass);
            return xClasses.map(q => (new aNS[q]()));
        }
    }
    IntraWeb.ObjectWithProps = ObjectWithProps;
    class NamedObject extends ObjectWithProps {
        Name = new IntraWeb.Props.ObjectName(this);
    }
    IntraWeb.NamedObject = NamedObject;
    class NamedArrayItem extends NamedObject {
        _Array = null;
        _NameRequired = false;
        _DesignText = null;
        constructor(aParentArray, aNameRequired = false) {
            super();
            if (aParentArray) {
                this._Array = aParentArray;
                aParentArray.Push(this);
            }
            this._NameRequired = aNameRequired;
            this._DesignText = this.Name;
        }
        BeforeParentRenders() { }
        RuntimeDelayLoad() { }
        AfterParse() {
            super.AfterParse();
            if (this._NameRequired && !this.Name.Value)
                throw Error('Name is required for ' + this.ClassName);
            if (!this._Array.Page._ReflectMode)
                this.RuntimeDelayLoad();
        }
    }
    IntraWeb.NamedArrayItem = NamedArrayItem;
    class NamedTextArrayItem extends NamedArrayItem {
        Text = new Atozed.Props.StringArray(this);
        GetParams() { return [this.Text]; }
        RuntimeDelayLoad() {
            super.RuntimeDelayLoad();
            this.DoUpdateFromData();
        }
    }
    IntraWeb.NamedTextArrayItem = NamedTextArrayItem;
    class NamedObjectArray extends Atozed.ObservableArrayOld {
        Parent = null;
        constructor(aParent) {
            super();
            this.Parent = aParent;
        }
        ByName(aName) {
            if (!aName)
                throw Error('Name is required.');
            const xNameLower = aName.toLowerCase();
            return this._InternalArray.find(q => xNameLower === q.Name.Value.toLowerCase());
        }
        CreateItem(aClassName) {
            const xNS = this._ArrayNamespace;
            if (!xNS)
                throw Error('Cannot find namespace for array.');
            const xClass = Atozed.ObjUtil.FindClass(aClassName, xNS);
            return new xClass(this);
        }
        _Page = undefined;
        get Page() {
            if (this._Page !== undefined)
                return this._Page;
            this._Page = null;
            if (this.Parent instanceof IntraWeb.Control) {
                this._Page = this.Parent.Page;
            }
            else if (this.Parent instanceof NamedArrayItem) {
                this._Page = this.Parent._Array.Page;
            }
            return this._Page;
        }
    }
    IntraWeb.NamedObjectArray = NamedObjectArray;
    class PropObject extends ObjectWithProps {
    }
    IntraWeb.PropObject = PropObject;
    class Background extends PropObject {
        Color = new IntraWeb.Props.Color(this);
    }
    IntraWeb.Background = Background;
    class Border extends PropObject {
        Color = new IntraWeb.Props.Color(this);
        Size = new IntraWeb.Props.Size(this);
        Style = new IntraWeb.Props.BorderStyle(this);
    }
    IntraWeb.Border = Border;
    class Font extends PropObject {
        Bold = new Atozed.Props.Boolean(this);
        Size = new IntraWeb.Props.Size(this);
        Weight = new Atozed.Props.String(this);
    }
    IntraWeb.Font = Font;
    class TextDecoration extends PropObject {
        Decoration = new Atozed.Props.String(this);
    }
    IntraWeb.TextDecoration = TextDecoration;
    class ActualSize {
        TotalWidth;
        TotalHeight;
    }
    IntraWeb.ActualSize = ActualSize;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Core.js.map