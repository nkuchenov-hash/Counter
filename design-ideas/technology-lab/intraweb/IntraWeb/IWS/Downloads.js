"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class Downloads extends IWS.Handler {
            static {
                IWS.Register(Downloads);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="Downloads"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPath = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                const xPage = xSite._Pages.find(aPage => aPage && typeof aPage === 'object' && 'Path' in aPage && aPage.Path === xPath);
                for (const xSlot of xSlots) {
                    xSlot.replaceChildren();
                    if (!xPage || typeof xPage !== 'object' || !('Downloads' in xPage) || !Array.isArray(xPage.Downloads))
                        continue;
                    const xList = document.createElement('ul');
                    xList.className = 'IwsDownloads';
                    const xGroup = xSlot.getAttribute('data-group');
                    for (const xEntry of xPage.Downloads) {
                        if (!xEntry || typeof xEntry !== 'object' || typeof xEntry.URL !== 'string'
                            || typeof xEntry.Title !== 'string' || !xEntry.Title.trim()
                            || (xGroup !== null && xEntry.Group !== xGroup))
                            continue;
                        try {
                            const xURL = new window.URL(xEntry.URL, xSite._Root);
                            if (!['http:', 'https:'].includes(xURL.protocol) || xURL.username || xURL.password
                                || (xURL.origin === xSite._Root.origin && !xURL.pathname.startsWith(xSite._Root.pathname)))
                                continue;
                            const xItem = document.createElement('li');
                            const xLink = document.createElement('a');
                            xLink.href = xURL.href;
                            xLink.textContent = xEntry.Title;
                            xItem.appendChild(xLink);
                            if (typeof xEntry.Description === 'string' && xEntry.Description.trim()) {
                                const xDescription = document.createElement('p');
                                xDescription.textContent = xEntry.Description;
                                xItem.appendChild(xDescription);
                            }
                            xList.appendChild(xItem);
                        }
                        catch (xError) {
                            console.warn('Could not resolve an IWS download URL.', xError);
                        }
                    }
                    if (xList.childElementCount)
                        xSlot.appendChild(xList);
                }
            }
        }
        IWS.Downloads = Downloads;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Downloads.js.map