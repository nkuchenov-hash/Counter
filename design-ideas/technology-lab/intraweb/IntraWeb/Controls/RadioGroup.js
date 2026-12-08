"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class RadioGroup extends IntraWeb.LayoutBase {
            Value = new Atozed.Props.String(this);
            WhenClicked = new IntraWeb.ControlEvent(this);
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Ordered; }
            CreateRoot() { return IntraWeb.New.Span(); }
            GetParams() { return [this.Value]; }
            static DesignGetIcon() { return '∷ '; }
            _CheckedRadio = null;
            get CheckedRadio() { return this._CheckedRadio; }
            set CheckedRadio(aValue) {
                this.Value.Value = aValue.Value.Value;
                this._CheckedRadio = aValue;
            }
            GroupName;
            constructor() {
                super();
                this.GroupName = IntraWeb.New.UniqueName();
            }
            UpdateFromDOM() {
                this.CheckedRadio === null;
                super.UpdateFromDOM();
            }
        }
        Controls.RadioGroup = RadioGroup;
        class Radio extends IntraWeb.Control {
            Text = new IntraWeb.Props.Text(this);
            Value = new Atozed.Props.String(this);
            WhenClicked;
            constructor() {
                super();
                this.WhenClicked = new IntraWeb.DomEvent(this, 'click', (...aArgs) => {
                    const xGroup = this.FindGroup();
                    if (xGroup)
                        xGroup.WhenClicked.Call(...aArgs);
                });
            }
            _Radio;
            _TextSpan;
            CreateRoot() {
                const xResult = IntraWeb.New.Label();
                this._Radio = IntraWeb.New.InputRadio();
                xResult.appendChild(this._Radio);
                this._TextSpan = IntraWeb.New.Span();
                xResult.appendChild(this._TextSpan);
                return xResult;
            }
            GetParams() { return [this.Text, this.Value]; }
            static DesignGetIcon() { return '◉ '; }
            get Checked() {
                const xGroup = this.FindGroup();
                return xGroup ? xGroup.CheckedRadio === this : this._Radio.checked;
            }
            FindGroup() {
                let xLayout = this.Cell.Layout;
                while (xLayout) {
                    if (xLayout instanceof RadioGroup)
                        return xLayout;
                    xLayout = xLayout.Cell ? xLayout.Cell.Layout : null;
                }
                return null;
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                const xGroup = this.FindGroup();
                if (xGroup && this._Radio.checked)
                    xGroup.CheckedRadio = this;
            }
            Render() {
                super.Render();
                const xGroup = this.FindGroup();
                if (xGroup) {
                    this._Radio.name = xGroup.GroupName;
                    if (xGroup.Value.HasText && this.Value.HasText) {
                        this._Radio.checked = xGroup.Value.Value === this.Value.Value;
                    }
                    else {
                        this._Radio.checked = xGroup.CheckedRadio === this;
                    }
                }
                else {
                    this._Radio.name = '';
                }
                this._Radio.value = this.Value.Value;
                this._TextSpan.innerHTML = this.Text.Output();
            }
        }
        Controls.Radio = Radio;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=RadioGroup.js.map