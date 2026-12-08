"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        var ArrayItems;
        (function (ArrayItems) {
            var Page;
            (function (Page) {
                class Resource extends IntraWeb.NamedTextArrayItem {
                    URL = new Atozed.Props.String(this);
                    GetParams() { return [this.URL]; }
                    RuntimeDelayLoad() {
                        super.RuntimeDelayLoad();
                        if (this.Text.HasText && this.URL.HasText)
                            throw Error('Cannot specify both .Text and .URL at the same time.');
                    }
                }
                Page.Resource = Resource;
                class Script extends Resource {
                    AttachToPage = new Atozed.Props.Boolean(this);
                    RuntimeDelayLoad() {
                        super.RuntimeDelayLoad();
                        if (!this.AttachToPage.Value) {
                            if (this.Text.HasText) {
                                IntraWeb.Loader.LoadJsFromString(this.Text.toString());
                            }
                            else if (this.Name.HasText || this.URL.HasText) {
                                const xURL = this.URL.HasText ? IntraWeb.URL.Expand(this.Page.UrlPath, this.URL.Value) : undefined;
                                IntraWeb.Loader.LoadJS(this.Name.Value, xURL);
                            }
                        }
                    }
                }
                Page.Script = Script;
                class Scripts extends IntraWeb.NamedObjectArray {
                }
                Page.Scripts = Scripts;
                class CSS extends Resource {
                }
                Page.CSS = CSS;
                class Styles extends IntraWeb.NamedObjectArray {
                }
                Page.Styles = Styles;
            })(Page = ArrayItems.Page || (ArrayItems.Page = {}));
        })(ArrayItems = Controls.ArrayItems || (Controls.ArrayItems = {}));
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Resources.js.map