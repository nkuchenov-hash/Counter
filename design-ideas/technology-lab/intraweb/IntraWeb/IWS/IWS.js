"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class SiteMap {
            _Root;
            _Pages;
            _Menus;
            constructor(aRoot, aPages, aMenus = null) {
                this._Root = aRoot;
                this._Pages = aPages.filter(aPage => !aPage || typeof aPage !== 'object' || !('Active' in aPage) || aPage.Active !== false);
                this._Menus = new Map(aMenus && typeof aMenus === 'object' && !Array.isArray(aMenus) ? Object.entries(aMenus) : []);
            }
        }
        IWS.SiteMap = SiteMap;
        class Handler {
        }
        IWS.Handler = Handler;
        function PageURL(aPath, aRoot) {
            const xURL = new window.URL(aPath.split('/').map(encodeURIComponent).join('/'), aRoot);
            if (aPath.toLowerCase() === 'index.iwml' || aPath.toLowerCase().endsWith('/index.iwml')) {
                return new window.URL('./', xURL).href;
            }
            xURL.pathname = xURL.pathname.slice(0, -5) + '.html';
            return xURL.href;
        }
        IWS.PageURL = PageURL;
        function IsPagePath(aPath) {
            return typeof aPath === 'string' && /\.iwml$/i.test(aPath) && !/[\\?#]/.test(aPath)
                && aPath.split('/').every(aPart => aPart && aPart !== '.' && aPart !== '..');
        }
        IWS.IsPagePath = IsPagePath;
        function SiteAsset(aSource, aRoot) {
            if (!aSource.trim())
                return null;
            try {
                const xURL = new window.URL(aSource, aRoot);
                if (xURL.origin === aRoot.origin && xURL.pathname.startsWith(aRoot.pathname)
                    && /^https?:$/.test(xURL.protocol) && !xURL.username && !xURL.password)
                    return xURL;
            }
            catch {
                return null;
            }
            return null;
        }
        IWS.SiteAsset = SiteAsset;
        function CurrentPage(aPageURL, aSite) {
            const xPath = decodeURIComponent(new window.URL(aPageURL).pathname.slice(aSite._Root.pathname.length));
            return aSite._Pages.find(aPage => aPage && typeof aPage === 'object' && 'Path' in aPage && aPage.Path === xPath);
        }
        IWS.CurrentPage = CurrentPage;
        function QueryParameter(aSlot, aAttribute, aDefault) {
            const xName = aSlot.getAttribute(aAttribute) || aDefault;
            if (!/^[A-Za-z][A-Za-z0-9_-]*$/.test(xName))
                throw Error('Use a simple query parameter name for ' + aAttribute + '.');
            return xName;
        }
        IWS.QueryParameter = QueryParameter;
        function AppendImage(aParent, aSource, aRoot, aClass) {
            try {
                const xURL = new window.URL(aSource, aRoot);
                if (xURL.protocol !== 'http:' && xURL.protocol !== 'https:')
                    return;
                const xImage = document.createElement('img');
                xImage.className = aClass;
                xImage.onerror = () => { xImage.remove(); };
                xImage.src = xURL.href;
                xImage.alt = '';
                xImage.loading = 'lazy';
                aParent.appendChild(xImage);
            }
            catch (xError) {
                console.warn('Could not resolve an IWS image.', xError);
            }
        }
        IWS.AppendImage = AppendImage;
        const _Handlers = [];
        function Register(aHandler) {
            if (!_Handlers.includes(aHandler))
                _Handlers.push(aHandler);
        }
        IWS.Register = Register;
        function ReadSite(aPageURL) {
            try {
                const xPage = new window.URL(aPageURL);
                if (xPage.origin !== window.location.origin)
                    return null;
                let xRoot = new window.URL('./', xPage);
                let xContents = Atozed.HTTP.Get(xRoot.href + 'IntraWeb.json', false);
                while (xContents === null && xRoot.pathname !== '/') {
                    xRoot = new window.URL('../', xRoot);
                    xContents = Atozed.HTTP.Get(xRoot.href + 'IntraWeb.json', false);
                }
                if (xContents === null)
                    return null;
                const xSite = JSON.parse(xContents.replace(/^\uFEFF/, ''));
                if (xSite?.ProjectType !== 'CMS' || !Array.isArray(xSite.Pages))
                    return null;
                return new SiteMap(xRoot, xSite.Pages, xSite.Menus);
            }
            catch (xError) {
                console.warn('Could not read the IWS site map.', xError);
                return null;
            }
        }
        function Init(aPageURL) {
            let xSite;
            function ReadCurrentSite() {
                if (xSite === undefined)
                    xSite = ReadSite(aPageURL);
                return xSite;
            }
            for (const xHandlerClass of _Handlers) {
                try {
                    const xHandler = new xHandlerClass();
                    xHandler.Initialize(aPageURL, ReadCurrentSite);
                }
                catch (xError) {
                    console.error('Could not initialize an IWS handler.', xError);
                }
            }
        }
        IWS.Init = Init;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=IWS.js.map