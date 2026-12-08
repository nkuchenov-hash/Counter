"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        let Resizing;
        (function (Resizing) {
            Resizing[Resizing["Disabled"] = 0] = "Disabled";
            Resizing[Resizing["Enabled"] = 1] = "Enabled";
            Resizing[Resizing["Horizontal"] = 2] = "Horizontal";
            Resizing[Resizing["Vertical"] = 3] = "Vertical";
        })(Resizing = Controls.Resizing || (Controls.Resizing = {}));
        class ResizingProp extends Atozed.Props.Enum {
            constructor(aObj) {
                super(aObj, Resizing, Resizing.Disabled, ['none', 'both', 'horizontal', 'vertical']);
            }
        }
        Controls.ResizingProp = ResizingProp;
        class EditMulti extends IntraWeb.Control {
            FixedWidthFont = new Atozed.Props.Boolean(this);
            Text = new Atozed.Props.StringArray(this);
            LineHeight = new Atozed.Props.String(this);
            Placeholder = new Atozed.Props.String(this);
            ReadOnly = new Atozed.Props.Boolean(this);
            Resizing = new ResizingProp(this);
            WordWrap = new Atozed.Props.Boolean(this, true);
            _TextArea = null;
            CreateRoot() {
                this._TextArea = IntraWeb.New.TextArea();
                if (IntraWeb.DesignerIsActive)
                    this.DisableFocus(this._TextArea);
                return this._TextArea;
            }
            GetParams() { return [this.Text]; }
            SelectLine(aLineNo) {
                aLineNo--;
                const xTextArea = this._TextArea;
                let xStartPos = 0;
                const xLines = this.Text.Value;
                for (let i = 0; i < xLines.length; i++) {
                    if (i === aLineNo)
                        break;
                    xStartPos += (xLines[i].length + 1);
                }
                const xEndPos = xLines[aLineNo].length + xStartPos;
                xTextArea.selectionStart = xStartPos;
                xTextArea.selectionEnd = xEndPos;
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                this.Text.AsString = this._TextArea.value;
            }
            Render() {
                super.Render();
                const xElem = this._TextArea;
                const s = xElem.style;
                if (this.DomChanged(this.Text))
                    xElem.value = this.Text.toString();
                this.SetAttribute('placeholder', this.Placeholder);
                xElem.readOnly = this.ReadOnly.Value;
                xElem.disabled = !this.GetEnabledState();
                xElem.removeAttribute('wrap');
                if (this.WordWrap.IsFalse)
                    xElem.wrap = 'off';
                if (this.FixedWidthFont.Value)
                    s.fontFamily = 'monospace';
                if (this.LineHeight.HasText)
                    s.lineHeight = this.LineHeight.AsString;
                s.resize = this.Resizing.Tag;
            }
            SelectAll() {
                this.QueueFunc(() => this._TextArea.select());
            }
        }
        Controls.EditMulti = EditMulti;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=EditMulti.js.map