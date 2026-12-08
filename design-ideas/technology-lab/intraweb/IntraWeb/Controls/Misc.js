"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class Definition extends IntraWeb.Control {
            _DomDfn = null;
            Text = new Atozed.Props.String(this, 'Definition');
            GetParams() { return [this.Text]; }
            CreateRoot() { return this._DomDfn = IntraWeb.New.Definition(); }
            Render() {
                super.Render();
                if (this.DomChanged(this.Text))
                    this._DomDfn.innerText = this.Text.Value;
            }
        }
        Controls.Definition = Definition;
        class HorizLine extends IntraWeb.Control {
            _HR = null;
            HAlign = new IntraWeb.Props.HAlignProp(this);
            CreateRoot() {
                this._HR = IntraWeb.New.HR();
                this._HR.style.marginTop = '0';
                this._HR.style.marginLeft = '0';
                return this._HR;
            }
            Render() {
                super.Render();
                this._HR.style.textAlign = this.HAlign.Tag;
            }
            GetParams() { return [this.Width]; }
        }
        Controls.HorizLine = HorizLine;
        class Gap extends Controls.SpanControl {
            Auto = new IntraWeb.Props.Size(this, '15');
            NeedsRendered() { return true; }
            GetParams() { return [this.Auto]; }
            GetDefaultVisibility() {
                return 'inline-block';
            }
            CreateRoot() {
                const xResult = super.CreateRoot();
                xResult.innerHTML = "\u200B";
                xResult.style.fontSize = '0em';
                return xResult;
            }
            Render() {
                this.Cell.CollapseFont();
                super.Render();
                let xOrientation = IntraWeb.LayoutOrientationEnum.Ordered;
                if (this.Auto.HasText) {
                    if (this.Cell.Layout)
                        xOrientation = this.Cell.Layout.LayoutOrientation;
                    if (xOrientation === IntraWeb.LayoutOrientationEnum.Vertical) {
                        this.Root.style.height = this.Auto.AsString;
                    }
                    else if (xOrientation === IntraWeb.LayoutOrientationEnum.Horizontal) {
                        this.Root.style.width = this.Auto.AsString;
                    }
                }
                this.Root.style.verticalAlign = 'middle';
            }
        }
        Controls.Gap = Gap;
        class Progress extends IntraWeb.Control {
            Max = new Atozed.Props.Float(this, 1);
            Value = new Atozed.Props.Float(this);
            _Progress;
            CreateRoot() { return this._Progress = IntraWeb.New.Progress(); }
            static DesignGetIcon() { return '⋯ '; }
            Render() {
                super.Render();
                this._Progress.value = this.Value.Value;
                this._Progress.max = this.Max.Value;
            }
        }
        Controls.Progress = Progress;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Misc.js.map