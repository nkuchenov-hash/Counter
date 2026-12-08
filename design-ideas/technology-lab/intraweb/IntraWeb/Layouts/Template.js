"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellTemplate extends IntraWeb.CellNone {
            _TagElement = null;
            get TagElement() { return this._TagElement; }
            Added() {
                super.Added();
                if (!this.IsParsing) {
                    this._TagElement = this.Layout.FillTag(this.Control);
                }
            }
            Removing() {
                super.Removing();
                if (!this.IsParsing) {
                    this.Layout.ClearTag(this.Control.Name.Value);
                    this._TagElement = null;
                }
            }
        }
        Controls.CellTemplate = CellTemplate;
        class Template extends IntraWeb.LayoutSpanBase {
            HTML = new IntraWeb.Props.HTML(this, [], false);
            URL = new Atozed.Props.String(this, '*');
            TaggedElements = {};
            _TemplateHTML = '';
            GetTemplateHTML() {
                if (this.HTML.HasText)
                    return this.HTML.AsString;
                return this._TemplateHTML;
            }
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Unordered; }
            GetParams() { return [this.URL]; }
            CreateCell(aCtrl) { return new CellTemplate(aCtrl); }
            ControlNameChanged(aCtrl, aOldName, aNewName) {
                if (this.IsParsing)
                    return;
                this.ClearTag(aOldName);
                this.FillTag(aCtrl);
            }
            ClearTag(aName) {
                const xElem = this.TaggedElements[aName];
                if (xElem)
                    xElem.replaceChildren();
            }
            FillTag(aCtrl) {
                const xElem = this.TaggedElements[aCtrl.Name.Value];
                if (xElem)
                    xElem.replaceChildren(aCtrl.Root);
                return xElem;
            }
            _DesignDropTagName;
            DesignBeginDrop(aDropControl, aTargetCtrl, aTargetData, aAddBefore = true) {
                this._DesignDropCtrl = aDropControl;
                this._DesignDropTagName = aTargetData;
            }
            DesignCommitDrop(aX, aY) {
                const xDropCtrl = this._DesignDropCtrl;
                const xName = this._DesignDropTagName;
                this._DesignDropCtrl = null;
                this._DesignDropTagName = undefined;
                if (this.Page.ControlsByName[xName]) {
                    IntraWeb.Dialogs.ShowMessage('A control with name ' + xName + ' already exists on the page.');
                    return false;
                }
                this.Cells.Add(xDropCtrl);
                if (xName)
                    xDropCtrl.Name.Value = xName;
                return true;
            }
            DesignCancelDrop() {
                this._DesignDropCtrl = null;
                this._DesignDropTagName = undefined;
            }
            InitCellListDOM() {
                if (!this.HTML.HasText) {
                    if (this.URL.HasText) {
                        let aURL = this.URL.Value;
                        if (IntraWeb.Boot.WordPressBody && aURL === '*') {
                            this._TemplateHTML = IntraWeb.Boot.WordPressBody;
                        }
                        else {
                            if (aURL === '*') {
                                aURL = IntraWeb.URL.ChangeExt(this.Page.URL, '_' + this.Name.Value + '.html');
                            }
                            aURL = IntraWeb.URL.Merge(this.Page.UrlPath, aURL);
                            this._TemplateHTML = Atozed.HTTP.Get(aURL);
                        }
                    }
                }
                const xHTML = this.GetTemplateHTML();
                if (xHTML) {
                    this.Root.innerHTML = this.ConvertTags(xHTML);
                    this.ApplyControlsToTags();
                }
            }
            ApplyControlsToTags() {
                this.TaggedElements = {};
                for (const xElem of this.Root.getElementsByClassName(IntraWeb.Boot.IWPrefix + 'Tag')) {
                    this.TaggedElements[xElem.id] = xElem;
                    xElem.replaceChildren();
                }
                for (const xCell of this) {
                    this.FillTag(xCell.Control);
                }
            }
            ConvertTags(aHTML) {
                const xDoc = new DOMParser().parseFromString(aHTML, 'text/html');
                const xOuterParts = xDoc.body.innerHTML.trim().split('{%');
                if (xOuterParts.length < 2)
                    return aHTML;
                aHTML = xOuterParts.shift();
                for (const xPart of xOuterParts) {
                    const xInnerParts = xPart.split('%}');
                    if (xInnerParts.length !== 2)
                        throw Error('Error parsing template: ' + xPart);
                    const xTagName = xInnerParts[0];
                    aHTML += '<span id="' + xTagName + '" class="' + IntraWeb.Boot.IWPrefix + 'Tag"></span>' + xInnerParts[1];
                }
                return aHTML;
            }
        }
        Controls.Template = Template;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Template.js.map