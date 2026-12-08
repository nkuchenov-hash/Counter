"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        var ArrayItems;
        (function (ArrayItems) {
            var DataForm;
            (function (DataForm) {
                class Field extends IntraWeb.NamedArrayItem {
                    DataType = new Atozed.Props.Enum(this, IntraWeb.PageItems.ColumnType, IntraWeb.PageItems.ColumnType.Auto);
                    ReadOnly = new Atozed.Props.Boolean(this);
                    Title = new Atozed.Props.String(this);
                    GetParams() { return [this.Title, this.DataType]; }
                }
                DataForm.Field = Field;
                class Fields extends IntraWeb.NamedObjectArray {
                }
                DataForm.Fields = Fields;
            })(DataForm = ArrayItems.DataForm || (ArrayItems.DataForm = {}));
        })(ArrayItems = Controls.ArrayItems || (Controls.ArrayItems = {}));
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class DataForm extends Controls.Form {
            ShowKey = new Atozed.Props.Boolean(this, false);
            DataSource = new IntraWeb.Props.DatasetSource(this);
            Fields = new Controls.ArrayItems.DataForm.Fields(this);
            ReadOnly = new Atozed.Props.Boolean(this);
            Controls = {};
            InitCellListDOM() {
                const xData = this.DataSource.Reference;
                if (xData) {
                    const xDS = xData.Dataset;
                    if (xDS) {
                        if (this.Fields.Length === 0) {
                            for (const xCol of xData.Fields) {
                                if (this.ShowKey.Value || !Atozed.Stringer.Same(xCol.Name.Value, xData.KeyName.Value)) {
                                    const xField = new Controls.ArrayItems.DataForm.Field(this.Fields);
                                    xField.Name.Value = xCol.Name.Value;
                                    xField.DataType.Value = xCol.ComputedType;
                                }
                            }
                        }
                    }
                    this.Fields.Lock();
                    const xColTypeEnum = IntraWeb.PageItems.ColumnType;
                    for (const xField of this.Fields) {
                        let xCtrl = null;
                        let xTitle = xField.Title.Value;
                        let xType = xField.DataType.Value;
                        const xBinding = new Atozed.Binding.Cursor(xDS.Cursor, xField.Name.Value);
                        let xReadOnly = xField.ReadOnly.Value || this.ReadOnly.Value || xData.ReadOnly.Value;
                        const xCol = xData.Fields.ByName(xField.Name.Value);
                        if (xCol) {
                            if (!xTitle)
                                xTitle = xCol.GetTitle();
                            if (xType === xColTypeEnum.Auto)
                                xType = xCol.DataType.Value;
                            xReadOnly = xReadOnly || xCol.ReadOnly.Value;
                            if (xCol.Name.Value === xData.KeyName.Value || xReadOnly) {
                                xCtrl = new Controls.Text();
                                xCtrl.Text.Binding = xBinding;
                            }
                        }
                        if (!xCtrl) {
                            if (xType === xColTypeEnum.Auto) {
                                xCtrl = new Controls.Edit();
                                xCtrl.Text.Binding = xBinding;
                            }
                            else if (xType === xColTypeEnum.Text) {
                                xCtrl = new Controls.Edit();
                                xCtrl.Text.Binding = xBinding;
                            }
                            else if (xType === xColTypeEnum.Memo) {
                                xCtrl = new Controls.EditMulti();
                                xCtrl.Text.Binding = xBinding;
                            }
                            else if (xType === xColTypeEnum.Int) {
                                xCtrl = new Controls.Edit();
                                xCtrl.Text.Binding = xBinding;
                            }
                            else if (xType === xColTypeEnum.Decimal) {
                                xCtrl = new Controls.Edit();
                                xCtrl.Text.Binding = xBinding;
                            }
                            else if (xType === xColTypeEnum.Date) {
                                IntraWeb.Control.EnsureLoadableIsLoaded('JQUI');
                                xCtrl = new IntraWeb.Controls['JQUI'].DatePicker();
                                const xAny = xCtrl;
                                xAny.Value.Binding = xBinding;
                            }
                            else if (xType === xColTypeEnum.Bool) {
                                xCtrl = new Controls.CheckBox();
                                xCtrl.Checked.Binding = xBinding;
                            }
                        }
                        if (!xCtrl)
                            throw Error('Unknown datatype: ' + xColTypeEnum[xType]);
                        this.Cells.Add(xCtrl);
                        this.Controls[xField.Name.Value] = xCtrl;
                        const xCell = xCtrl.Cell;
                        xCell.DoInitDOM();
                        xCell.Title.Value = xTitle ? xTitle : xField.Name.Value;
                    }
                    super.InitCellListDOM();
                }
            }
            GetParams() { return [this.DataSource]; }
        }
        Controls.DataForm = DataForm;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=DataForm.js.map