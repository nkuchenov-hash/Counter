"use strict";
var IntraWeb;
(function (IntraWeb) {
    var PageItems;
    (function (PageItems) {
        let ColumnType;
        (function (ColumnType) {
            ColumnType[ColumnType["Auto"] = 0] = "Auto";
            ColumnType[ColumnType["Text"] = 1] = "Text";
            ColumnType[ColumnType["Memo"] = 2] = "Memo";
            ColumnType[ColumnType["Int"] = 3] = "Int";
            ColumnType[ColumnType["Decimal"] = 4] = "Decimal";
            ColumnType[ColumnType["Date"] = 5] = "Date";
            ColumnType[ColumnType["Bool"] = 6] = "Bool";
        })(ColumnType = PageItems.ColumnType || (PageItems.ColumnType = {}));
        class DebugOptions extends IntraWeb.PropObject {
            CellBorders = new Atozed.Props.Boolean(this);
        }
        PageItems.DebugOptions = DebugOptions;
        class ServerOptions extends IntraWeb.PropObject {
            CallbackURI = new Atozed.Props.String(this);
        }
        PageItems.ServerOptions = ServerOptions;
    })(PageItems = IntraWeb.PageItems || (IntraWeb.PageItems = {}));
})(IntraWeb || (IntraWeb = {}));
(function (IntraWeb) {
    var Transient;
    (function (Transient) {
        const _Dummy = 45;
    })(Transient = IntraWeb.Transient || (IntraWeb.Transient = {}));
})(IntraWeb || (IntraWeb = {}));
(function (IntraWeb) {
    class TransientCodeInfo {
        Script;
        Namespace;
    }
    class Page extends IntraWeb.Controls.Div {
        Test = new Atozed.Props.Boolean(this);
        Debug = new IntraWeb.PageItems.DebugOptions();
        Server = new IntraWeb.PageItems.ServerOptions();
        WhenAfterRender = new IntraWeb.PageEvent(this);
        WhenBeforeRender = new IntraWeb.PageEvent(this);
        WhenHidden = new IntraWeb.PageEvent(this);
        WhenInvalidated = new IntraWeb.PageEvent(this);
        WhenLoaded = new IntraWeb.PageEvent(this);
        WhenPropertyChanged = new IntraWeb.PageEvent(this);
        WhenReady = new IntraWeb.PageEvent(this);
        WhenResized = new IntraWeb.PageEvent(this);
        WhenShown = new IntraWeb.PageEvent(this);
        WhenTest = new IntraWeb.PageEvent(this);
        WhenUpdate = new IntraWeb.PageEvent(this);
        GetPage() { return this; }
        GetIsPage() { return true; }
        static DesignGetIcon() { return '📄'; }
        _ScrollWidth = 0;
        _ScrollHeight = 0;
        static async LoadCode(aURL) {
            aURL = IntraWeb.URL.Merge(IntraWeb.URL.ExpansionPaths.ProjectRoot, aURL);
            const xUrlBase = aURL.slice(0, -5);
            await IntraWeb.Loader.LoadScriptsAsync('', [xUrlBase + '.gen.js', xUrlBase + '.js'], false);
        }
        static CreateFromURL(aURL) {
            aURL = IntraWeb.URL.Merge(IntraWeb.URL.ExpansionPaths.ProjectRoot, aURL);
            const xIWML = new IntraWeb.IWML();
            return xIWML.ParseURL(aURL);
        }
        DoResize() {
            if (this.Code) {
                this.WhenResized.Call();
                this.DoRender();
            }
        }
        PageClass = null;
        _InstanceID = 0;
        get InstanceID() { return this._InstanceID; }
        set InstanceID(value) { this._InstanceID = value; }
        _TrackID = 2;
        get TrackID() { return this._TrackID; }
        set TrackID(value) { this._TrackID = value; }
        ControlsByName = new Object();
        ControlsByPUID = new Object();
        _PuidGenerator = -1;
        NewPUID() { return this._PuidGenerator--; }
        Properties = new IntraWeb.ObjectWithDynamicProps();
        Data = new IntraWeb.Controls.ArrayItems.Page.DataItems(this);
        Scripts = new IntraWeb.Controls.ArrayItems.Page.Scripts(this);
        Styles = new IntraWeb.Controls.ArrayItems.Page.Styles(this);
        Code = null;
        _ReflectMode = false;
        _URL = null;
        get URL() { return this._URL; }
        UrlPath = null;
        CreateCell(aCtrl) {
            return new IntraWeb.CellNone(aCtrl);
        }
        constructor(aURL = null) {
            super();
            this._ScrollOverflowDefault = 'auto';
            if (aURL) {
                const xURL = new window.URL(IntraWeb.URL.Expand(aURL));
                this._URL = xURL.origin + xURL.pathname;
                this.UrlPath = IntraWeb.URL.GetPath(this._URL);
                this._IwmlParams = xURL.searchParams;
            }
        }
        FindControl(aName) {
            const xResult = this.ControlsByName[aName];
            if (xResult === null)
                throw Error('Control ' + aName + ' not found.');
            return xResult;
        }
        GetURL(aURL, aThrowOnError = true) {
            aURL = IntraWeb.URL.Expand(this.UrlPath, aURL);
            return IntraWeb.URL.Get(aURL, aThrowOnError);
        }
        PushPropertiesToCode() {
            if (this.Code) {
                for (const xPropName in this.Properties) {
                    if (xPropName.startsWith('_'))
                        continue;
                    const xValStr = this.Properties[xPropName].toString();
                    Atozed.ObjUtil.SetProperty(this.Code, xPropName, xValStr);
                }
            }
        }
        PullPropertiesFromCode() {
            if (this.Code) {
                for (const xPropName in this.Properties) {
                    if (xPropName.startsWith('_'))
                        continue;
                    const xCode = this.Code;
                    if (xCode[xPropName] !== undefined) {
                        this.Properties[xPropName] = xCode[xPropName];
                    }
                }
            }
        }
        Unload() {
            if (!this.Code)
                return;
            const xInfo = this.Code.__CodeInfo;
            if (xInfo) {
                document.head.removeChild(xInfo.Script);
                delete this.Code.__CodeInfo;
                delete IntraWeb.Transient[xInfo.Namespace];
            }
        }
        static _TempPageID = 1;
        _ControlID = 1;
        AfterParse() {
            const LoadAttachedScript = () => {
                let xCode = new Array();
                for (const xScript of this.Scripts) {
                    if (xScript.AttachToPage.Value) {
                        xCode = xCode.concat(xScript.Text.Value);
                    }
                }
                const xObjs = this.GetObjsWithPUIDs();
                for (const xObj of xObjs) {
                    if (xObj instanceof IntraWeb.Renderer) {
                        const xRenderer = xObj;
                        for (const xPropName in xRenderer.ClientEvents) {
                            const xValue = xRenderer.ClientEvents[xPropName];
                            if (xValue) {
                                if (!xRenderer.Name.HasText)
                                    xRenderer.Name.Value = 'AutoControl' + this._ControlID++;
                                const xFuncName = 'When' + xRenderer.Name.Value + xPropName;
                                const xLines = Atozed.Stringer.SplitLines(xValue);
                                if (xLines.length === 1) {
                                    xCode.push(xFuncName + '() {');
                                    xCode.push(xLines[0]);
                                    xCode.push('}');
                                }
                                else {
                                    xLines[0] = xFuncName + xLines[0];
                                    xCode = xCode.concat(xLines);
                                }
                            }
                        }
                    }
                }
                if (xCode.length && this.Code)
                    throw Error('Code has already been loaded.');
                if (!this.Code && !this._ReflectMode && !IntraWeb.DesignerIsActive) {
                }
            };
            super.AfterParse();
            this.Data.Lock();
            this.Scripts.Lock();
            this.Styles.Lock();
            if (!this._ReflectMode && !IntraWeb.DesignerIsActive) {
                LoadAttachedScript();
            }
            if (this.Code) {
                for (const xName in this.ControlsByName) {
                    if (this.Code[xName])
                        throw Error('Control field already has a value: ' + xName);
                    this.Code[xName] = this.ControlsByName[xName];
                }
                this.CheckEvents();
            }
            this.PushPropertiesToCode();
            const xObjs = this.GetObjsWithPUIDs();
            for (const xObj of xObjs) {
                xObj.ClearServerChanges();
            }
            if (!this.PUID)
                this.PUID = this.NewPUID();
            this.WhenLoaded.Init('WhenLoaded');
            this.WhenLoaded.Call();
        }
        CheckEvents() {
            const xEvents = new Set(Object.getOwnPropertyNames(this.Code.constructor.prototype).filter(q => q.startsWith('When')));
            const xCtrls = ['Page'];
            for (const xKey of Object.keys(this.Code)) {
                if (this.Code[xKey] instanceof IntraWeb.Control)
                    xCtrls.push(xKey);
            }
            for (const xCtrlName of xCtrls) {
                let xCtrl = this;
                if (xCtrlName !== 'Page')
                    xCtrl = this.Code[xCtrlName];
                for (const xKey of Object.keys(xCtrl).filter(q => !q.startsWith('_'))) {
                    if (xCtrl[xKey] instanceof Atozed.Props.Event) {
                        if (!xKey.startsWith('When'))
                            throw Error('Events must have When prefix: ' + xKey);
                        xEvents.delete('When' + xCtrlName + xKey.slice(4));
                    }
                }
            }
            if (xEvents.size)
                throw Error('Unmatched events. Check for mispellings and typos.\n'
                    + Array.from(xEvents).join('\n'));
        }
        CreateRoot() { return IntraWeb.New.Div(); }
        InitDOM() {
            super.InitDOM();
            this.AddInternalEvent(window, 'resize', () => this.DoResize());
        }
        GetPuidObjectsInternal(aList) {
            for (const xData of this.Data) {
                aList.push(xData);
            }
            super.GetPuidObjectsInternal(aList);
        }
        WhenControlNameChanged = new IntraWeb.ControlEvent(this);
        ControlNameChanged(aCtrl, aOldName, aNewName) {
            super.ControlNameChanged(aCtrl, aOldName, aNewName);
            this.WhenControlNameChanged.Call(aCtrl, aOldName, aNewName);
        }
        AddObjName(aName, aObj) {
            if (aName) {
                if (this.ControlsByName[aName])
                    throw Error('Control name is already in use: ' + aName);
                this.ControlsByName[aName] = aObj;
            }
        }
        RemoveObjName(aName) {
            delete this.ControlsByName[aName];
        }
        ApplyUpdate(aJSON, aPerformChecks = true) {
            const ApplyPuidUpdate = (aDestObj, aSrcData) => {
                for (const xPropName in aSrcData) {
                    const xSrcData = aSrcData[xPropName];
                    const xDestProp = aDestObj[xPropName];
                    if (xDestProp instanceof Atozed.Props.StringArray) {
                        const xDestStrings = xDestProp;
                        xDestStrings.Value = xSrcData;
                    }
                    else if (xDestProp instanceof Atozed.Props.Property) {
                        this.SetStreamValue(xDestProp, xSrcData.toString());
                    }
                    else if (Atozed.TypeOf(xDestProp).IsObject) {
                        ApplyPuidUpdate(xDestProp, xSrcData);
                    }
                    else {
                        Atozed.ObjUtil.SetProperty(aDestObj, xPropName, xSrcData.toString());
                    }
                }
            };
            const xInPacket = JSON.parse(aJSON);
            if (aPerformChecks) {
                if (!this._InstanceID) {
                    this._InstanceID = xInPacket.InstanceID;
                }
                else if (this._InstanceID !== xInPacket.InstanceID) {
                    throw Error('InstanceID mismatch.');
                }
                if (this._TrackID + 1 !== xInPacket.TrackID)
                    throw Error('InstanceID mismatch.');
                this._TrackID = xInPacket.TrackID + 1;
            }
            let xRedirectURL = null;
            for (const xCmdObj of xInPacket.Commands) {
                const xCmdText = xCmdObj.Command.toUpperCase();
                if (xCmdText === 'UPDATE') {
                    const xCmd = xCmdObj;
                    const xObj = this.ControlsByPUID[xCmd.PUID];
                    if (!xObj)
                        throw Error('PUID not found: ' + xCmd.PUID);
                    ApplyPuidUpdate(xObj, xCmd.Data);
                    this.PushPropertiesToCode();
                }
                else if (xCmdText === 'NEW') {
                    const xCmd = xCmdObj;
                    const xCtrl = IntraWeb.Control.NewByName(xCmd.Class, false);
                    let xLayout = this;
                    if (xCmd.ParentPUID)
                        xLayout = this.ControlsByPUID[xCmd.ParentPUID];
                    if (xCtrl instanceof IntraWeb.Component) {
                        xLayout.AddComponent(xCtrl);
                    }
                    else {
                        xLayout.Cells.Add(xCtrl, xCmd.Position);
                    }
                    xCtrl.PUID = xCmd.PUID;
                }
                else if (xCmdText === 'REDIRECT') {
                    IntraWeb.App.PageMgr.Remove(this);
                    this.Unload();
                    const xCmd = xCmdObj;
                    xRedirectURL = xCmd.URL;
                }
                else {
                    throw Error('Unknown update command: ' + xCmdText);
                }
            }
            if (xRedirectURL)
                location.assign(xRedirectURL);
        }
        ExecuteServerEvent(aSource, aName, aArgs) {
            const AddUpdateCommands = (aCmds) => {
                const xObjs = this.GetObjsWithPUIDs();
                for (const xObj of xObjs) {
                    let xData;
                    if (xObj instanceof IntraWeb.Controls.ArrayItems.Page.Data) {
                        xData = xObj.GetChanges();
                    }
                    else {
                        xData = xObj.GetServerUpdateObj();
                    }
                    if (xData && xObj.PUID > 0) {
                        const xOut = new IntraWeb.Transport.UpdateCommand();
                        xOut.PUID = xObj.PUID;
                        xOut.Data = xData;
                        aCmds.push(xOut);
                    }
                }
            };
            if (aSource.ServerEvents.Value.indexOf(aName) < 0)
                return;
            let xServerURI = this.Server.CallbackURI.Value.trim();
            if (xServerURI.toUpperCase().startsWith(':MSG:')) {
                const xMsg = xServerURI.substring(5);
                window.alert(xMsg);
                return;
            }
            if (this.UrlPath)
                xServerURI = IntraWeb.URL.Expand(this.UrlPath, xServerURI);
            xServerURI = IntraWeb.URL.Expand(window.location.href, xServerURI);
            this.PullPropertiesFromCode();
            const xOutPacket = new IntraWeb.Transport.Packet();
            xOutPacket.InstanceID = this._InstanceID;
            xOutPacket.TrackID = this._TrackID;
            AddUpdateCommands(xOutPacket.Commands);
            if (aSource) {
                const xEvent = new IntraWeb.Transport.EventCallCommand();
                xEvent.PUID = aSource.PUID;
                xEvent.Name = aName;
                xOutPacket.Commands.push(xEvent);
            }
            const xHTTP = new Atozed.HTTP();
            xHTTP.ContentType = 'application/json';
            xHTTP.WithCredentials = true;
            const xOutString = JSON.stringify(xOutPacket);
            const xReplyText = xHTTP.Post(xServerURI, xOutString);
            let xMimeType = '';
            const xParts = xHTTP.Request.getResponseHeader('Content-Type').split(';');
            if (xParts)
                xMimeType = xParts[0].toUpperCase();
            if (xMimeType === 'APPLICATION/JSON') {
                this.ApplyUpdate(xReplyText);
            }
            else if (xMimeType === 'TEXT/IWML') {
                IntraWeb.App.PageMgr.Remove(this);
                this.Unload();
                const xIWML = new IntraWeb.IWML();
                const xPage = xIWML.Parse(xReplyText);
                IntraWeb.App.PageMgr.Hide(xPage);
            }
            else {
                throw Error('Unsupported MIME response: ' + xMimeType);
            }
        }
        GetServerUpdateObj() {
            let xResult = super.GetServerUpdateObj();
            if (!xResult)
                xResult = {};
            xResult.Properties = this.Properties;
            return xResult;
        }
        _Target;
        get Target() { return this._Target; }
        InsertToDOM(aTarget = IntraWeb.Boot.Target) {
            this._Target = aTarget;
            for (const xElem of Array.from(document.head.children)) {
                if (xElem._IW_Temp)
                    xElem.remove();
            }
            for (const xStyle of this.Styles) {
                let xLoaded;
                if (xStyle.Text.HasText) {
                    xLoaded = IntraWeb.Loader.LoadCssFromString(xStyle.Text.AsString);
                }
                else if (xStyle.Name.HasText || xStyle.URL.HasText) {
                    const xURL = xStyle.URL.HasText ? IntraWeb.URL.Expand(this.Page.UrlPath, xStyle.URL.Value) : undefined;
                    xLoaded = IntraWeb.Loader.LoadCSS(xStyle.Name.Value, xURL);
                }
                if (xLoaded)
                    xLoaded._IW_Temp = true;
            }
            this.DoRender();
            aTarget.replaceChildren(this.Root);
            this.DoAfterDomComplete();
        }
        _IwmlParams = null;
        WebParam(aName, aDeepSearch = true) {
            if (this._IwmlParams) {
                for (const xParam of this._IwmlParams.entries()) {
                    if (xParam[0].toLowerCase() === aName.toLowerCase()) {
                        return xParam[1];
                    }
                }
            }
            if (aDeepSearch)
                return IntraWeb.Boot.Params.AsString(aName, '', '');
            return null;
        }
        GetEnabledState() {
            return this.Enabled.Value;
        }
        AfterDomComplete() {
            if (this.Code) {
                this.Code.DOM = Object.fromEntries(Array.from(document.querySelectorAll('[id]')).map(el => [el.id, el]));
                this.WhenReady.Call();
                this.WhenUpdate.Call();
                if (this.Test.Value) {
                    IntraWeb.Tester.TestLayout(this);
                    this.WhenTest.Call();
                }
            }
        }
        _InitialResizeCalled = false;
        Render() {
            const xTitleChanged = this._PropChangesDom.includes(this.Title);
            super.Render();
            if (xTitleChanged) {
                const xSeo = document.querySelector('meta[name="iws-seo-title"]')?.content;
                document.title = xSeo || (this.Title.HasText ? this.Title.Value : '');
            }
            if (!this._InitialResizeCalled) {
                this._InitialResizeCalled = true;
                this.QueueFunc(() => this.DoResize());
            }
        }
        _Invalidated = false;
        Invalidate(aSetFlagOnly = false) {
            if (this._Invalidated)
                return;
            this._Invalidated = true;
            if (!this.ReflectMode && !aSetFlagOnly) {
                this.QueueFunc(() => {
                    this.WhenInvalidated.Call();
                    if (this._Invalidated)
                        this.DoRender();
                });
            }
        }
        DoRender() {
            this.WhenBeforeRender.Call();
            super.DoRender();
            this.DoAfterRender();
            this.WhenAfterRender.Call();
            this._Invalidated = false;
        }
        UpdateFromDOM() {
            super.UpdateFromDOM();
            this.WhenUpdate.Call();
        }
        Refresh() {
            this.UpdateFromDOM();
            this.DoRender();
        }
        GetDatasetByName(aName) {
            const xResult = this.Data.ByName(aName);
            if (!xResult)
                throw Error('Data [' + aName + '] not found.');
            return xResult.Dataset;
        }
    }
    IntraWeb.Page = Page;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Page.js.map