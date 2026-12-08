"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class EditBase extends IntraWeb.Control {
            AutoCompletes = new Atozed.Props.StringArray(this);
            Hint = new Atozed.Props.String(this);
            WhenChanging = new IntraWeb.DomEvent(this, 'input');
            WhenChanged = new IntraWeb.DomEvent(this, 'change');
            WhenKeyDown = new IntraWeb.DomEvent(this, 'keydown');
            WhenKeyUp = new IntraWeb.DomEvent(this, 'keyup');
            WhenKeyPressed = new IntraWeb.DomEvent(this, 'keypress');
            _Input = null;
            _DataList = null;
            CreateRoot() {
                this._Input = IntraWeb.New.InputText();
                if (IntraWeb.DesignerIsActive)
                    this.DisableFocus(this._Input);
                return this._Input;
            }
            static DesignGetIcon() { return '⌶ '; }
            Render() {
                super.Render();
                this._Input.type = this.GetInputType();
                if (this.DomChanged(this.AutoCompletes)) {
                    let xDL = this._DataList;
                    if (xDL) {
                        xDL.innerHTML = '';
                    }
                    if (this.AutoCompletes.Value.length) {
                        if (!xDL) {
                            xDL = this._DataList = IntraWeb.New.DataList();
                            xDL.id = IntraWeb.New.UniqueName('Edit');
                            this.Root.parentElement.appendChild(this._DataList);
                            this.Root.setAttribute('list', this._DataList.id);
                        }
                        for (const x of this.AutoCompletes.Value) {
                            IntraWeb.New.Option(xDL, x);
                        }
                    }
                }
                this.SetHint(this.Root, this.Hint.Value);
            }
            SelectAll() {
                this.QueueFunc(() => this._Input.select());
            }
        }
        Controls.EditBase = EditBase;
        let EditType;
        (function (EditType) {
            EditType[EditType["Text"] = 0] = "Text";
            EditType[EditType["Password"] = 1] = "Password";
            EditType[EditType["EMail"] = 2] = "EMail";
            EditType[EditType["URL"] = 3] = "URL";
            EditType[EditType["Telephone"] = 4] = "Telephone";
            EditType[EditType["Search"] = 5] = "Search";
        })(EditType = Controls.EditType || (Controls.EditType = {}));
        class Edit extends EditBase {
            Placeholder = new Atozed.Props.String(this);
            ReadOnly = new Atozed.Props.Boolean(this);
            Text = new Atozed.Props.String(this);
            Type = new Atozed.Props.Enum(this, EditType, EditType.Text, ['text', 'password', 'email', 'url', 'tel', 'search']);
            GetParams() { return [this.Text]; }
            GetInputType() { return this.Type.Tag; }
            Render() {
                super.Render();
                this.SetAttribute('placeholder', this.Placeholder);
                this._Input.type = this.Type.Tag;
                this._Input.value = this.Text.Value;
                this._Input.readOnly = this.ReadOnly.Value;
            }
            DoRender() {
                super.DoRender();
                this._Input.disabled = !this.GetEnabledState(this.Text);
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                this.Text.Value = this._Input.value;
            }
        }
        Controls.Edit = Edit;
        class EditNumBase extends EditBase {
            Min = new Atozed.Props.Float(this, Number.MIN_SAFE_INTEGER);
            Max = new Atozed.Props.Float(this, Number.MAX_SAFE_INTEGER);
            Step = new Atozed.Props.Float(this, 1);
            Value = new Atozed.Props.Float(this);
            GetParams() { return [this.Value]; }
            Render() {
                super.Render();
                this._Input.min = this.Min.AsString;
                this._Input.max = this.Max.AsString;
                this._Input.step = this.Step.AsString;
                this._Input.value = this.Value.AsString;
            }
            DoRender() {
                super.DoRender();
                this._Input.disabled = !this.GetEnabledState(this.Value);
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                this.Value.Value = Number(this._Input.value);
            }
        }
        Controls.EditNumBase = EditNumBase;
        class EditNum extends EditNumBase {
            Placeholder = new Atozed.Props.String(this);
            GetInputType() { return 'number'; }
            static DesignGetIcon() { return '⇅ '; }
            Render() {
                super.Render();
                this._Input.placeholder = this.Placeholder.Value;
            }
        }
        Controls.EditNum = EditNum;
        class Slider extends EditNumBase {
            GetInputType() { return 'range'; }
        }
        Controls.Slider = Slider;
        let EditDateTimeType;
        (function (EditDateTimeType) {
            EditDateTimeType[EditDateTimeType["Date"] = 0] = "Date";
            EditDateTimeType[EditDateTimeType["DateTime"] = 1] = "DateTime";
            EditDateTimeType[EditDateTimeType["Month"] = 2] = "Month";
            EditDateTimeType[EditDateTimeType["Time"] = 3] = "Time";
        })(EditDateTimeType = Controls.EditDateTimeType || (Controls.EditDateTimeType = {}));
        class EditDateTime extends EditBase {
            Min = new Atozed.Props.DateTime(this);
            Max = new Atozed.Props.DateTime(this);
            Step = new Atozed.Props.Int(this);
            Value = new Atozed.Props.DateTime(this);
            Type = new Atozed.Props.Enum(this, EditDateTimeType, EditDateTimeType.Date, ['date', 'datetime-local', 'month', 'time']);
            GetParams() { return [this.Value]; }
            GetInputType() { return this.Type.Tag; }
            Render() {
                super.Render();
                this._Input.min = this.Min.AsString;
                this._Input.max = this.Max.AsString;
                this._Input.step = this.Step.AsString;
                const xValue = this.Value.Value;
                if (xValue === null) {
                    this._Input.value = '';
                    return;
                }
                const xIsoString = new Date(xValue.getTime() - xValue.getTimezoneOffset() * 60000).toISOString();
                if (this.Type.Value === EditDateTimeType.Date) {
                    this._Input.value = xIsoString.split('T')[0];
                }
                else if (this.Type.Value === EditDateTimeType.DateTime) {
                    this._Input.value = xIsoString.slice(0, 16);
                }
                else if (this.Type.Value === EditDateTimeType.Month) {
                    this._Input.value = xIsoString.slice(0, 7);
                }
                else if (this.Type.Value === EditDateTimeType.Time) {
                    this._Input.value = xIsoString.slice(11, 16);
                }
                else {
                    throw Error('Unknown type EditDateTimeType.');
                }
            }
            DoRender() {
                super.DoRender();
                this._Input.disabled = !this.GetEnabledState(this.Value);
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                const xValue = this._Input.value;
                if (xValue === '') {
                    this.Value.Value = null;
                }
                else if (this.Type.Value === EditDateTimeType.Date) {
                    this.Value.Value = new Date(xValue + 'T00:00');
                }
                else if (this.Type.Value === EditDateTimeType.DateTime) {
                    this.Value.Value = new Date(xValue);
                }
                else if (this.Type.Value === EditDateTimeType.Month) {
                    this.Value.Value = new Date(xValue + '-01T00:00');
                }
                else if (this.Type.Value === EditDateTimeType.Time) {
                    const xParts = xValue.split(':').map(Number);
                    const xDT = new Date();
                    xDT.setHours(xParts[0], xParts[1], 0, 0);
                    this.Value.Value = xDT;
                }
                else {
                    throw Error('Unknown type EditDateTimeType.');
                }
            }
        }
        Controls.EditDateTime = EditDateTime;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Edit.js.map