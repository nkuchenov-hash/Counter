"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class IFrame extends IntraWeb.Control {
            _Frame;
            get DomFrame() { return this._Frame; }
            HTML = new IntraWeb.Props.HTML(this, [], false);
            URL = new IntraWeb.Props.URL(this);
            GetParams() { return [this.URL]; }
            CreateRoot() { return this._Frame = IntraWeb.New.IFrame(); }
            static DesignGetIcon() { return '⟨H⟩ '; }
            Render() {
                super.Render();
                if (this.DomChanged(this.URL)) {
                    if (this.HTML.HasText) {
                        this._Frame.removeAttribute('src');
                        this._Frame.srcdoc = this.HTML.AsString;
                    }
                    else {
                        this._Frame.removeAttribute('srcdoc');
                        if (this.URL.HasText) {
                            const xURL = IntraWeb.URL.EnsureDefaultDoc(this.URL.Output(), 'html');
                            this._Frame.src = xURL;
                        }
                        else {
                            this._Frame.removeAttribute('src');
                        }
                    }
                }
            }
        }
        Controls.IFrame = IFrame;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=IFrame.js.map