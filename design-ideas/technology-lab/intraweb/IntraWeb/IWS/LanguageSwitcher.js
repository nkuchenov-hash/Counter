"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class LanguageSwitcher extends IWS.Handler {
            static {
                IWS.Register(LanguageSwitcher);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="LanguageSwitcher"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPage = IWS.CurrentPage(aPageURL, xSite);
                const xLinks = document.createDocumentFragment();
                if (xPage && typeof xPage === 'object' && 'TranslationGroup' in xPage
                    && typeof xPage.TranslationGroup === 'string' && xPage.TranslationGroup.trim()) {
                    const xLanguages = new Set(['Language' in xPage && typeof xPage.Language === 'string' ? xPage.Language.toLowerCase() : '']);
                    for (const xPeer of xSite._Pages) {
                        if (!xPeer || typeof xPeer !== 'object' || xPeer === xPage
                            || !('TranslationGroup' in xPeer) || xPeer.TranslationGroup !== xPage.TranslationGroup
                            || !('Path' in xPeer) || !IWS.IsPagePath(xPeer.Path) || !('Language' in xPeer)
                            || typeof xPeer.Language !== 'string' || !/^[a-z]{2,8}(?:-[a-z0-9]{1,8})*$/i.test(xPeer.Language)
                            || xLanguages.has(xPeer.Language.toLowerCase()))
                            continue;
                        xLanguages.add(xPeer.Language.toLowerCase());
                        const xLink = document.createElement('a');
                        xLink.href = IWS.PageURL(xPeer.Path, xSite._Root);
                        xLink.setAttribute('hreflang', xPeer.Language);
                        xLink.setAttribute('lang', xPeer.Language);
                        xLink.textContent = 'LanguageLabel' in xPeer && typeof xPeer.LanguageLabel === 'string' && xPeer.LanguageLabel.trim()
                            ? xPeer.LanguageLabel : xPeer.Language;
                        xLinks.appendChild(xLink);
                    }
                }
                for (const xSlot of xSlots) {
                    xSlot.hidden = !xLinks.childElementCount;
                    xSlot.replaceChildren(xLinks.cloneNode(true));
                }
            }
        }
        IWS.LanguageSwitcher = LanguageSwitcher;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=LanguageSwitcher.js.map