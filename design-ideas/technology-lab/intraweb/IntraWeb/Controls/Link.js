"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class Link extends IntraWeb.Control {
            _DomAnchor;
            Text = new IntraWeb.Props.Text(this);
            Hint = new Atozed.Props.String(this);
            URL = new IntraWeb.Props.URL(this);
            NewWindow = new Atozed.Props.Boolean(this);
            Target = new Atozed.Props.String(this);
            Relation = new Atozed.Props.String(this);
            WhenClicked = new IntraWeb.DomEvent(this, 'click');
            GetParams() { return [this.Text, this.URL]; }
            CreateRoot() { return this._DomAnchor = IntraWeb.New.Anchor(); }
            DesignInit() {
                super.DesignInit();
                this.Text.Value = 'Link';
            }
            Render() {
                super.Render();
                let xURL = '';
                if (this.URL.HasText)
                    xURL = IntraWeb.URL.Expand(this.Page.UrlPath, this.URL.Output());
                if (this.Text.HasText) {
                    this._DomAnchor.innerHTML = this.Text.Output();
                }
                else if (xURL !== '') {
                    this._DomAnchor.innerText = xURL;
                }
                else {
                    this._DomAnchor.innerText = '';
                }
                if (this.NewWindow.Value) {
                    this._DomAnchor.target = '_blank';
                    this._DomAnchor.rel = 'noopener noreferrer';
                }
                else {
                    this._DomAnchor.target = this.Target.Value;
                    this._DomAnchor.rel = this.Relation.Value;
                }
                if (this.GetEnabledState()) {
                    if (IntraWeb.DesignerIsActive) {
                        this._DomAnchor.href = 'javascript:void(0);';
                    }
                    else {
                        if (Atozed.Stringer.HasText(xURL)) {
                            this._DomAnchor.href = xURL;
                        }
                        else {
                            this._DomAnchor.href = 'javascript:;';
                        }
                    }
                }
                else {
                    this._DomAnchor.removeAttribute('href');
                }
                this.SetHint(this._DomAnchor, this.Hint.Value);
            }
        }
        Controls.Link = Link;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Link.js.map