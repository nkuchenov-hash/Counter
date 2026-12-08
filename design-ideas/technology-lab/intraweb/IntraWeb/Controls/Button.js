"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class Button extends IntraWeb.LayoutBase {
            Hint = new Atozed.Props.String(this);
            LineHeight = new Atozed.Props.String(this);
            Text = new IntraWeb.Props.Text(this);
            TextHAlign = new IntraWeb.Props.HAlignProp(this, IntraWeb.Props.HAlign.Center);
            GetParams() { return [this.Text]; }
            WhenClicked = new IntraWeb.DomEvent(this, 'click');
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Horizontal; }
            static DesignGetIcon() { return '▭ '; }
            _Button;
            CreateRoot() {
                return this._Button = IntraWeb.New.Button();
            }
            DesignInit() {
                super.DesignInit();
                this.Text.Value = 'Button';
            }
            ShowAsDefaultAction(aValue) {
                this._Button.style.fontWeight = aValue ? 'bold' : '';
            }
            Render() {
                super.Render();
                const xButton = this._Button;
                const s = xButton.style;
                if (!this.Cells.Length) {
                    if (this.DomChanged(this.Text))
                        xButton.innerHTML = this.Text.Output();
                }
                xButton.disabled = !this.GetEnabledState();
                this.SetHint(xButton, this.Hint.Value);
                if (!this.TextHAlign.IsDefaultValue)
                    s.textAlign = this.TextHAlign.Tag;
                if (this.LineHeight.HasText)
                    s.lineHeight = this.LineHeight.AsString;
            }
        }
        Controls.Button = Button;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Button.js.map