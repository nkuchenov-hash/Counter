"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class ListBoxBase extends IntraWeb.Control {
            Items = new Atozed.Props.StringArray(this);
            Placeholder = new Atozed.Props.String(this);
            RowCount = new Atozed.Props.Int(this, -1);
            Values = new Atozed.Props.StringArray(this);
            WhenSelectionChanged = new IntraWeb.DomEvent(this, 'change');
            _Select = null;
            CreateRoot() {
                return this._Select = IntraWeb.New.Select();
            }
            Render() {
                super.Render();
                this._Select.disabled = !this.GetEnabledState();
                this._Select.options.length = 0;
                if (this.Placeholder.HasText) {
                    const x = IntraWeb.New.Option(null, this.Placeholder.Value);
                    x.disabled = true;
                    this._Select.options.add(x);
                }
                const xItems = this.Items.Value;
                for (let i = 0; i < xItems.length; i++) {
                    const xOpt = IntraWeb.New.Option(null, xItems[i]);
                    xOpt.value = String(i);
                    this._Select.options.add(xOpt);
                }
                this._Select.size = this.RowCount.Value;
            }
        }
        Controls.ListBoxBase = ListBoxBase;
        class ListBoxMulti extends ListBoxBase {
            SelectedIndexes = new Atozed.Props.NumberArray(this);
            _SelectedIndexesParsed;
            SelectedTexts = new Atozed.Props.StringArray(this);
            _SelectedTextsParsed;
            SelectedValues = new Atozed.Props.StringArray(this);
            _SelectedValuesParsed;
            GetTextsForSelectedIndexes(aProp) {
                const xResult = new Array();
                const xTexts = aProp.Value;
                for (const i of this.SelectedIndexes.Value) {
                    xResult.push(xTexts[i]);
                }
                return xResult;
            }
            SetTextsForSelectedIndexes(aProp, aValues) {
                const xProp = aProp.Value;
                const xResult = new Array();
                for (const x of aValues) {
                    const i = xProp.indexOf(x);
                    if (i > -1)
                        xResult.push(i);
                }
                this.SelectedIndexes.Value = xResult;
            }
            constructor() {
                super();
                if (!IntraWeb.DesignerIsActive) {
                    const xListBox = this;
                    this.SelectedIndexes.WhenSetValue.Attach((aObj, aValue) => {
                        if (xListBox.IsParsing)
                            xListBox._SelectedIndexesParsed = aValue;
                    });
                    this.SelectedIndexes.WhenChanged.Attach(() => {
                        xListBox.SelectedTexts.DoUpdateToData();
                        xListBox.SelectedValues.DoUpdateToData();
                    });
                    this.SelectedTexts.WhenGetValue.Attach(() => {
                        return xListBox.GetTextsForSelectedIndexes(xListBox.Items);
                    });
                    this.SelectedTexts.WhenSetValue.Attach((aObj, aValue) => {
                        if (xListBox.IsParsing) {
                            xListBox._SelectedTextsParsed = aValue;
                        }
                        else {
                            xListBox.SetTextsForSelectedIndexes(xListBox.Items, aValue);
                        }
                        return;
                    });
                    this.SelectedValues.WhenGetValue.Attach(() => {
                        return xListBox.GetTextsForSelectedIndexes(xListBox.Values);
                    });
                    this.SelectedValues.WhenSetValue.Attach((aObj, aValue) => {
                        if (xListBox.IsParsing) {
                            xListBox._SelectedValuesParsed = aValue;
                        }
                        else {
                            xListBox.SetTextsForSelectedIndexes(xListBox.Values, aValue);
                        }
                    });
                }
            }
            AfterParse() {
                super.AfterParse();
                if (this._SelectedIndexesParsed)
                    this.SelectedIndexes.Value = this._SelectedIndexesParsed;
                if (this._SelectedTextsParsed)
                    this.SelectedTexts.Value = this._SelectedTextsParsed;
                if (this._SelectedValuesParsed)
                    this.SelectedValues.Value = this._SelectedValuesParsed;
            }
            InitDOM() {
                super.InitDOM();
                this._Select.multiple = true;
            }
            SelectAll() {
                const xList = new Array();
                for (let i = 0; i < this.Items.Value.length; i++) {
                    xList.push(i);
                }
                this.SelectedIndexes.Value = xList;
            }
            DeselectAll() {
                this.SelectedIndexes.Value = [];
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                const xList = new Array;
                for (const x of this._Select.options) {
                    if (x.selected)
                        xList.push(Number(x.value));
                }
                this.SelectedIndexes.Value = xList;
            }
            Render() {
                super.Render();
                const xList = this.SelectedIndexes.Value;
                for (const x of this._Select.options) {
                    x.selected = xList.includes(Number(x.value));
                }
            }
        }
        Controls.ListBoxMulti = ListBoxMulti;
        class ListBox extends ListBoxBase {
            Index = new Atozed.Props.Int(this, -1);
            _IndexParsed;
            Text = new Atozed.Props.String(this);
            Value = new Atozed.Props.String(this);
            SelectedValue() {
                const xIdx = this.Index.Value;
                if (xIdx < 0)
                    return null;
                return this.Values.Value[xIdx];
            }
            constructor() {
                super();
                if (!IntraWeb.DesignerIsActive) {
                    const xListBox = this;
                    this.Text.WhenGetValue.Attach(() => {
                        if (xListBox.Index.Value < 0)
                            return '';
                        return xListBox.Items.Value[xListBox.Index.Value];
                    });
                    this.Text.WhenSetValue.Attach((aObj, aValue) => {
                        if (xListBox.IsParsing)
                            return;
                        if (aValue) {
                            const xIndex = xListBox.Items.Value.indexOf(aValue);
                            if (xIndex < 0)
                                throw Error(aValue + ' not found in .Items.');
                            xListBox.Index.Value = xIndex;
                        }
                        else {
                            xListBox.Index.Value = -1;
                        }
                        return;
                    });
                    this.Value.WhenSetValue.Attach((aObj, aValue) => {
                        if (xListBox.IsParsing)
                            return;
                        if (aValue) {
                            const xIndex = xListBox.Values.Value.indexOf(aValue);
                            if (xIndex < 0)
                                throw Error(aValue + ' not found in .Values.');
                            xListBox.Index.Value = xIndex;
                        }
                        else {
                            xListBox.Index.Value = -1;
                        }
                        return;
                    });
                    this.Value.WhenGetValue.Attach(() => {
                        if (xListBox.Index.Value < 0)
                            return '';
                        return xListBox.Values.Value[xListBox.Index.Value];
                    });
                    this.Index.WhenSetValue.Attach((aObj, aValue) => {
                        if (xListBox.IsParsing) {
                            xListBox._IndexParsed = aValue;
                            return;
                        }
                        if (aValue >= xListBox.Items.Value.length)
                            throw Error('Index out of bounds.');
                    });
                    this.Index.WhenChanged.Attach(() => {
                        xListBox.Text.DoUpdateToData();
                        xListBox.Value.DoUpdateToData();
                    });
                    this.Items.WhenChanged.Attach(() => {
                        if (xListBox.Index.Value >= xListBox.Items.Value.length)
                            xListBox.Index.Value = -1;
                    });
                }
            }
            AfterParse() {
                super.AfterParse();
                if (this._IndexParsed !== undefined)
                    this.Index.Value = this._IndexParsed;
            }
            Render() {
                super.Render();
                this._Select.value = '';
                if (this.Index.Value > -1) {
                    this._Select.value = String(this.Index.Value);
                }
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                if (this._Select.value) {
                    this.Index.Value = Number(this._Select.value);
                }
                else {
                    this.Index.Value = -1;
                }
            }
        }
        Controls.ListBox = ListBox;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=ListBox.js.map