"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CheckBox extends Controls.SpanControl {
            Checked = new Atozed.Props.Boolean(this);
            Hint = new Atozed.Props.String(this);
            Text = new IntraWeb.Props.Text(this);
            WhenClicked = new IntraWeb.DomEvent(this, 'click');
            _CheckBox;
            _Label;
            CreateRoot() {
                const xResult = super.CreateRoot();
                this._CheckBox = IntraWeb.New.InputCheckBox();
                if (IntraWeb.DesignerIsActive) {
                    this.DisableFocus(this._CheckBox);
                    this.DisableClick(this._CheckBox);
                }
                this._Label = IntraWeb.New.Label(this._CheckBox);
                xResult.appendChild(this._CheckBox);
                xResult.appendChild(this._Label);
                return xResult;
            }
            GetParams() { return [this.Text]; }
            static DesignGetIcon() { return '☑ '; }
            DesignInit() {
                super.DesignInit();
                this.Text.Value = 'Checkbox';
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                this.Checked.Value = this._CheckBox.checked;
            }
            Render() {
                super.Render();
                const xLabel = this._Label;
                let xText = this.Text.Output();
                if (xText)
                    xText = '&nbsp;' + xText;
                xLabel.innerHTML = xText;
                this.SetHint(xLabel, this.Hint.Value);
                const xCB = this._CheckBox;
                xCB.checked = this.Checked.Value;
                xCB.disabled = !this.GetEnabledState();
                this.SetHint(xCB, this.Hint.Value);
            }
        }
        Controls.CheckBox = CheckBox;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Checkbox.js.map