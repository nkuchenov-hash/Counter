"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        const _IndexFile = 'Index.iwml';
        class Breadcrumbs extends IWS.Handler {
            static {
                IWS.Register(Breadcrumbs);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="Breadcrumbs"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPage = new window.URL(aPageURL);
                const xPath = decodeURIComponent(xPage.pathname.slice(xSite._Root.pathname.length));
                this.Render(xSlots, xSite._Pages, xSite._Root.href, xPath);
            }
            Render(aSlots, aPages, aRoot, aPath) {
                for (const xSlot of aSlots)
                    xSlot.replaceChildren();
                if (aPath === _IndexFile)
                    return;
                const xTitles = new Map();
                for (const xPage of aPages) {
                    if (xPage && typeof xPage === 'object' && 'Path' in xPage && 'Title' in xPage
                        && typeof xPage.Path === 'string' && typeof xPage.Title === 'string') {
                        xTitles.set(xPage.Path, xPage.Title);
                    }
                }
                if (!xTitles.has(aPath))
                    return;
                const xTrail = [aPath];
                const xFolders = aPath.split('/');
                xFolders.pop();
                while (xFolders.length) {
                    const xParent = xFolders.join('/') + '/' + _IndexFile;
                    if (xParent !== aPath && xTitles.has(xParent))
                        xTrail.unshift(xParent);
                    xFolders.pop();
                }
                if (xTitles.has(_IndexFile))
                    xTrail.unshift(_IndexFile);
                const xNav = document.createElement('nav');
                xNav.setAttribute('aria-label', 'Breadcrumbs');
                const xList = IntraWeb.New.OrderedList(xNav);
                for (const xPath of xTrail) {
                    const xParts = xPath.split('/');
                    const xFile = xParts.pop();
                    let xTitle = xTitles.get(xPath);
                    if (!xTitle) {
                        xTitle = xFile === _IndexFile ? xParts.at(-1) || 'Home' : xFile.slice(0, -5);
                    }
                    const xItem = IntraWeb.New.ListItem(xList);
                    if (xPath === aPath) {
                        xItem.setAttribute('aria-current', 'page');
                        xItem.textContent = xTitle;
                        continue;
                    }
                    const xLink = document.createElement('a');
                    const xFolder = xParts.map(encodeURIComponent).join('/');
                    xLink.href = xFolder ? aRoot + xFolder + '/' : aRoot;
                    xLink.textContent = xTitle;
                    xItem.appendChild(xLink);
                }
                for (const xSlot of aSlots)
                    xSlot.replaceChildren(xNav.cloneNode(true));
            }
        }
        IWS.Breadcrumbs = Breadcrumbs;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Breadcrumbs.js.map