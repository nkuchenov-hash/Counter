"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        var HTML;
        (function (HTML) {
            class HtmlBase extends IntraWeb.Control {
                Content = new IntraWeb.Props.HTML(this);
                ID = new Atozed.Props.String(this);
                Lang = new Atozed.Props.String(this);
                Title = new Atozed.Props.String(this);
                static DesignGetIcon() { return '🏷'; }
                _Element = null;
                get Element() { return this._Element; }
                GetParams() { return [this.Content]; }
                CreateRoot() { return this._Element = this.CreateElement(); }
                UpdateInnerHTML() { this._Element.innerHTML = this.Content.AsString; }
                Render() {
                    this.SetAttribute('style', null);
                    super.Render();
                    this.SetAttribute('id', this.ID);
                    this.SetAttribute('lang', this.Lang);
                    this.SetAttribute('title', this.Title);
                    if (this.DomChanged(this.Content))
                        this.UpdateInnerHTML();
                }
            }
            HTML.HtmlBase = HtmlBase;
            class Span extends HtmlBase {
                CreateElement() { return IntraWeb.New.Span(); }
            }
            HTML.Span = Span;
            class Div extends HtmlBase {
                CreateElement() { return IntraWeb.New.Div(); }
            }
            HTML.Div = Div;
            class P extends HtmlBase {
                CreateElement() { return IntraWeb.New.Paragraph(); }
            }
            HTML.P = P;
            class SVG extends Div {
                _SVG;
                get SVG() { return this._SVG; }
                UpdateInnerHTML() { this._SVG.innerHTML = this.Content.AsString; }
                CreateElement() {
                    const xDiv = super.CreateElement();
                    this._SVG = IntraWeb.New.SVG(xDiv);
                    return xDiv;
                }
            }
            HTML.SVG = SVG;
        })(HTML = Controls.HTML || (Controls.HTML = {}));
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=HTML.js.map