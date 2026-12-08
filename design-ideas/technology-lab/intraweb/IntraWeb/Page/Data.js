"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        var ArrayItems;
        (function (ArrayItems) {
            var Page;
            (function (Page) {
                class Field extends IntraWeb.NamedArrayItem {
                    Title = new Atozed.Props.String(this);
                    GetTitle() {
                        return this.Title.Value ? this.Title.Value : this.Name.Value;
                    }
                    GetParams() { return [this.Title, this.DataType]; }
                    DataType = new Atozed.Props.Enum(this, IntraWeb.PageItems.ColumnType, IntraWeb.PageItems.ColumnType.Auto);
                    ComputedType;
                    Default = new Atozed.Props.String(this);
                    ReadOnly = new Atozed.Props.Boolean(this);
                    Required = new Atozed.Props.Boolean(this);
                }
                Page.Field = Field;
                class Fields extends IntraWeb.NamedObjectArray {
                }
                Page.Fields = Fields;
                class Data extends Page.Resource {
                    _Dataset = new Atozed.Data.Dataset();
                    get Dataset() { return this._Dataset; }
                    Fields = new Fields(this);
                    KeyName = new Atozed.Props.String(this);
                    ReadOnly = new Atozed.Props.Boolean(this);
                    SortBy = new Atozed.Props.String(this);
                    SortOrder = new IntraWeb.Props.SortOrderProp(this, Atozed.Data.SortOrder.Asc);
                    constructor(aParentArray) { super(aParentArray, true); }
                    LoadData() {
                        let xData;
                        if (!this.Page._ReflectMode && this.URL.HasText) {
                            xData = this.Page.GetURL(this.URL.Value);
                        }
                        else if (this.Text.HasText) {
                            xData = this.Text.AsString;
                        }
                        else {
                            return;
                        }
                        this.URL.Value = '';
                        this.Text.Value = [];
                        this.LoadJSON(xData);
                    }
                    LoadJSON(aJSON) {
                        this.Page.Invalidate();
                        const xDS = this._Dataset;
                        xDS.LoadJSON(aJSON);
                        if (this.SortBy.HasText)
                            xDS.Sort(this.SortBy.Value, this.SortOrder.Value);
                        const xRow1 = xDS.Cursor.Data;
                        if (this.KeyName.HasText) {
                            xDS.KeyName = this.KeyName.Value;
                        }
                        else {
                            this.KeyName.Unlock();
                            this.KeyName.Value = xDS.KeyName;
                            this.KeyName.Lock();
                        }
                        if (xRow1) {
                            if (!this.Fields.Length) {
                                for (const xFieldName in xRow1) {
                                    const xVal = xRow1[xFieldName];
                                    const xType = typeof xVal;
                                    if (xType !== 'object') {
                                        const xField = new ArrayItems.Page.Field(this.Fields);
                                        xField.Name.Value = xFieldName;
                                    }
                                }
                            }
                        }
                        this.Fields.Lock();
                        for (const xField of this.Fields) {
                            xField.ComputedType = xField.DataType.Value;
                        }
                        if (xRow1) {
                            for (const xField of this.Fields) {
                                if (xField.ComputedType === IntraWeb.PageItems.ColumnType.Auto) {
                                    const xVal = xRow1[xField.Name.Value];
                                    const xType = Atozed.TypeOf(xVal);
                                    if (xType.IsString) {
                                        xField.ComputedType = IntraWeb.PageItems.ColumnType.Text;
                                    }
                                    else if (xType.IsNumber) {
                                        xField.ComputedType = IntraWeb.PageItems.ColumnType.Decimal;
                                    }
                                    else if (xType.IsBoolean) {
                                        xField.ComputedType = IntraWeb.PageItems.ColumnType.Bool;
                                    }
                                    else {
                                        throw Error('Cannot compute type for: ' + xType);
                                    }
                                }
                            }
                        }
                        if (this.Fields.Length) {
                            xDS.RowDefaults = {};
                            for (const xField of this.Fields) {
                                if (xField.Name.Value === this.KeyName.Value)
                                    continue;
                                let xVal;
                                if (xField.ComputedType === IntraWeb.PageItems.ColumnType.Text
                                    || xField.ComputedType === IntraWeb.PageItems.ColumnType.Memo
                                    || xField.ComputedType === IntraWeb.PageItems.ColumnType.Date) {
                                    xVal = xField.Default.HasText ? xField.Default.Value : '';
                                }
                                else if (xField.ComputedType === IntraWeb.PageItems.ColumnType.Bool) {
                                    xVal = false;
                                    if (xField.Default.HasText)
                                        xVal = Atozed.Stringer.TrueOrFalse(xField.Default.Value);
                                }
                                else if (xField.ComputedType === IntraWeb.PageItems.ColumnType.Int
                                    || xField.ComputedType === IntraWeb.PageItems.ColumnType.Decimal) {
                                    xVal = 0;
                                    if (xField.Default.HasText)
                                        xVal = Number(xField.Default.Value);
                                }
                                else {
                                    throw Error('Unable to determine field default value.');
                                }
                                xDS.RowDefaults[xField.Name.Value] = xVal;
                            }
                        }
                    }
                    AfterParse() {
                        super.AfterParse();
                        this.LoadData();
                    }
                    GetChanges() {
                        let xResult = null;
                        const xChanges = this.Dataset.GetChanges();
                        if (xChanges) {
                            if (!xResult)
                                xResult = new IntraWeb.Transport.Dataset();
                            xResult.Updates = xChanges;
                        }
                        if (xResult)
                            this.Dataset.Commit();
                        return xResult;
                    }
                }
                Page.Data = Data;
                class DataItems extends IntraWeb.NamedObjectArray {
                    HasChanges() {
                        for (const xData of this) {
                            if (xData.Dataset.HasChanges())
                                return true;
                        }
                        return false;
                    }
                }
                Page.DataItems = DataItems;
            })(Page = ArrayItems.Page || (ArrayItems.Page = {}));
        })(ArrayItems = Controls.ArrayItems || (Controls.ArrayItems = {}));
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Data.js.map