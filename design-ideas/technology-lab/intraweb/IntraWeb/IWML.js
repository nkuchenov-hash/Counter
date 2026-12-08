"use strict";
var IntraWeb;
(function (IntraWeb) {
    class IWML extends Atozed.ACORN {
        _AutoLoadCode = true;
        get AutoLoadCode() {
            return this._AutoLoadCode && !this.ReflectMode && !IntraWeb.DesignerIsActive;
        }
        set AutoLoadCode(aValue) { this._AutoLoadCode = aValue; }
        ReflectMode = false;
        UrlPath = null;
        _URL = null;
        get URL() { return this._URL; }
        _Page = null;
        SetRootObj(aObj) {
            super.SetRootObj(aObj);
            this._Page = aObj;
        }
        EnsurePropExists(aObj, aName) {
            if (aObj instanceof IntraWeb.ObjectWithDynamicProps) {
                aObj[aName] = null;
                return null;
            }
            return super.EnsurePropExists(aObj, aName);
        }
        ObjectComplete(aObj) {
            super.ObjectComplete(aObj);
            if (aObj instanceof IntraWeb.ObjectWithProps)
                aObj.AfterParse();
        }
        ParseURL(aURL, aThrowOnGetError = true, aObj = null) {
            const xData = this.GetURL(aURL, aThrowOnGetError);
            if (xData === null)
                return null;
            this._URL = aURL;
            return this.Parse(xData, aObj);
        }
        Parse(aData, aObj = null) {
            return super.Parse(aData, aObj);
        }
        ParseContents(aData, aURL) {
            this._URL = aURL;
            return this.Parse(aData);
        }
        GetURL(aURL, aThrowOnError = true) {
            aURL = IntraWeb.URL.EnsureDefaultDoc(aURL, '.iwml');
            this.Throw(!IntraWeb.URL.IsIWML(aURL), 'URL does not appear to be an .iwml file.\r\n' + aURL);
            return IntraWeb.URL.Get(aURL, aThrowOnError, true);
        }
        CheckSubType(aValue, aVer, aParams) {
            this.Throw(aValue.toUpperCase() !== 'IWML', 'IWML tag not found.');
            this.CheckVersion(aVer, 1, 'IWML');
        }
        ParsingSetPropInner(aObj, aName, aValue) {
            const xProp = aObj[aName];
            if (xProp instanceof Atozed.Props.Property) {
                this._Page.SetStreamValue(xProp, aValue);
                return true;
            }
            return false;
        }
        Throw(aTest, aMsg) { super.Throw(aTest, aMsg, 'IWML'); }
        SetNameAndPUID(aObj, aValue) {
            if (aValue) {
                this.Throw(aValue.indexOf('[') >= 0, 'Invalid control name: ' + aValue);
                const xParts = aValue.split('.');
                aObj.Name.Value = xParts[0];
                if (xParts[1])
                    aObj.PUID = Number(xParts[1]);
            }
        }
        CreateRootObj(aClassName, aName = null, aParam = null) {
            const xResult = new IntraWeb.Page(this.URL);
            xResult.PageClass = aClassName;
            this.SetNameAndPUID(xResult, aName);
            xResult._ReflectMode = this.ReflectMode;
            if (this.UrlPath)
                xResult.UrlPath = this.UrlPath;
            if (aClassName !== 'Page') {
                let xCodeClass = Atozed.ObjUtil.FindClass(aClassName, null, false);
                if (xCodeClass) {
                    xResult.Code = new xCodeClass(xResult);
                    if (!(xResult.Code instanceof IntraWeb.Code))
                        throw Error('Code class must descend from IntraWeb.Code.');
                }
            }
            xResult.ReflectMode = this.ReflectMode;
            return xResult;
        }
        ParsingListGet(aParent, aPropName) {
            if (!aPropName)
                aPropName = 'Cells';
            const xProp = aParent[aPropName];
            if (xProp === undefined) {
                this.Throw(true, 'List not found as property: ' + aPropName);
            }
            else if (xProp.constructor === Array) {
                return aParent.Cells;
            }
            return xProp;
        }
        ParsingListAddControl(aParent, aItemType, aItemName, aItemParam) {
            let xLayout = null;
            let xCtrl = null;
            if (aParent instanceof IntraWeb.Page) {
                xLayout = this._Page;
            }
            else if (aParent instanceof IntraWeb.LayoutBase) {
                xLayout = aParent;
            }
            else {
                this.Throw(true, 'No layout available for addition of control: ' + aItemType);
            }
            if (xLayout) {
                xCtrl = IntraWeb.Control.NewByName(aItemType, this.ReflectMode, IntraWeb.URL.GetPath(this.URL));
                xCtrl.IsParsing = true;
                this.AssignObjName(aItemName, xCtrl);
                if (xCtrl.IsComponent) {
                    xLayout.AddComponent(xCtrl);
                }
                else {
                    xLayout.Cells.Add(xCtrl);
                }
                if (aItemParam)
                    xCtrl.SetParam(aItemParam);
            }
            return xCtrl;
        }
        ParsingListArrayItem(aArray, aItemType, aItemName, aItemParam) {
            const xItem = aArray.CreateItem(aItemType);
            this.Throw(!xItem, 'Unknown class type: ' + aItemType);
            xItem.Page = aArray.Page;
            if (aItemName)
                this.AssignObjName(aItemName, xItem);
            if ((xItem instanceof IntraWeb.Controls.ArrayItems.Page.Data) && aItemName) {
                this._Page.AddObjName(aItemName, xItem);
            }
            if (aItemParam)
                xItem.SetParam(aItemParam);
            return xItem;
        }
        AssignObjName(aNameAndPUID, aObj) {
            this.SetNameAndPUID(aObj, aNameAndPUID);
        }
        ParsingListAdd(aParent, aList, aItemType, aItemName, aItemParam) {
            if (aList instanceof IntraWeb.NamedObjectArray) {
                const xArray = aList;
                return this.ParsingListArrayItem(xArray, aItemType, aItemName, aItemParam);
            }
            return this.ParsingListAddControl(aParent, aItemType, aItemName, aItemParam);
        }
        CreateListItemObj(aClassName, aName = null) {
            this.Throw(true, 'CreateListItemObj not used by IWML. Call incorrect.');
            throw Error();
        }
    }
    IntraWeb.IWML = IWML;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=IWML.js.map