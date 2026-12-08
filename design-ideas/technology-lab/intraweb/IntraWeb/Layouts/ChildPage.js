"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class ChildPage extends IntraWeb.LayoutDivBase {
            _ChildPage;
            LoadPage(aPage) {
                this.Clear();
                if (this._ChildPage)
                    this._ChildPage.Unload();
                this._ChildPage = aPage;
                if (!aPage.Cells.Length)
                    return;
                this.Cells.Add(aPage);
                this.DoRender();
            }
            LoadURL(aURL) {
                this.LoadPage(IntraWeb.Page.CreateFromURL(aURL));
            }
            LoadIWML(aData) {
                const xIWML = new IntraWeb.IWML();
                this.LoadPage(xIWML.Parse(aData));
            }
            Clear() {
                this.Cells.Clear();
            }
        }
        Controls.ChildPage = ChildPage;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=ChildPage.js.map