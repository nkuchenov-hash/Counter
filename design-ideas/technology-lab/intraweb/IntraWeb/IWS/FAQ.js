"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class FAQ extends IWS.Handler {
            static {
                IWS.Register(FAQ);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="FAQ"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPath = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                const xPage = xSite._Pages.find(aPage => aPage && typeof aPage === 'object' && 'Path' in aPage && aPage.Path === xPath);
                if (!xPage || typeof xPage !== 'object' || !('FAQ' in xPage) || !Array.isArray(xPage.FAQ))
                    return;
                for (const xSlot of xSlots) {
                    const xContent = document.createDocumentFragment();
                    for (const xEntry of xPage.FAQ) {
                        if (!xEntry || typeof xEntry.Question !== 'string' || !xEntry.Question.trim() || !Array.isArray(xEntry.Answer))
                            continue;
                        const xDetails = document.createElement('details');
                        xDetails.className = 'IwsFAQ';
                        const xSummary = document.createElement('summary');
                        xSummary.textContent = xEntry.Question;
                        xDetails.appendChild(xSummary);
                        for (const xBlock of xEntry.Answer) {
                            if (!xBlock || typeof xBlock.Text !== 'string' || !xBlock.Text.trim())
                                continue;
                            const xParagraph = document.createElement('p');
                            if (typeof xBlock.URL === 'string') {
                                const xLink = this.Link(xBlock.URL, xBlock.Text, xSite._Root);
                                if (typeof xBlock.Before === 'string')
                                    xParagraph.append(xBlock.Before);
                                if (xLink)
                                    xParagraph.appendChild(xLink);
                                else
                                    xParagraph.append(xBlock.Text);
                                if (typeof xBlock.After === 'string')
                                    xParagraph.append(xBlock.After);
                            }
                            else if (xBlock.Heading === true) {
                                const xHeading = document.createElement('strong');
                                xHeading.textContent = xBlock.Text;
                                xParagraph.appendChild(xHeading);
                            }
                            else {
                                xParagraph.textContent = xBlock.Text;
                            }
                            xDetails.appendChild(xParagraph);
                        }
                        if (xDetails.childElementCount > 1)
                            xContent.appendChild(xDetails);
                    }
                    xSlot.replaceChildren(xContent);
                }
            }
            Link(aURL, aText, aRoot) {
                try {
                    const xURL = new window.URL(aURL, aRoot);
                    if (!['http:', 'https:'].includes(xURL.protocol) || xURL.username || xURL.password)
                        return null;
                    const xLink = document.createElement('a');
                    xLink.href = xURL.href;
                    xLink.textContent = aText;
                    return xLink;
                }
                catch {
                    return null;
                }
            }
        }
        IWS.FAQ = FAQ;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=FAQ.js.map