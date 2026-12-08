"use strict";
var IntraWeb;
(function (IntraWeb) {
    class PageLoader {
        ID;
        Description = '';
        constructor(aID) {
            this.ID = aID;
        }
        GetIwmlURL() {
            if (this.ID.endsWith('/'))
                return this.ID + 'Index.iwml';
            return this.ID + '.iwml';
        }
        GetIsolatedURL() {
            return IntraWeb.Boot.LoaderURL + '?' + IntraWeb.Boot.ProjectSubPath + this.ID;
        }
        _CodeLoaded = false;
        async LoadCode() {
            await IntraWeb.Page.LoadCode(this.GetIwmlURL());
            this._CodeLoaded = true;
        }
        New() {
            if (!this._CodeLoaded)
                throw new Error('Code not loaded for page ' + this.ID);
            return IntraWeb.Page.CreateFromURL(this.GetIwmlURL()).Code;
        }
        Show() {
            const xPage = this.New();
            xPage.Show();
            return xPage;
        }
    }
    IntraWeb.PageLoader = PageLoader;
    class PageMgr {
        _ActivePage;
        get ActivePage() { return this._ActivePage; }
        _Pages = new Array();
        get Pages() { return this._Pages; }
        Remove(aPage) {
            this._Pages = this._Pages.filter((a) => a !== aPage);
        }
        Show(aPage) {
            this.Remove(aPage);
            this._ActivePage = aPage;
            this.Pages.push(aPage);
            aPage.InsertToDOM();
            aPage.WhenShown.Call();
        }
        Hide(aPage) {
            if (this.Pages.length === 1)
                throw Error('Cannot hide the last page.');
            this.Remove(aPage);
            aPage.WhenHidden.Call();
            aPage = this.Pages[this.Pages.length - 1];
            this.Show(aPage);
        }
    }
    IntraWeb.PageMgr = PageMgr;
    class App {
        static PageMgr = new PageMgr();
        static UserPages;
    }
    IntraWeb.App = App;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=PageMgr.js.map