"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class SiteSearch extends IWS.Handler {
            static {
                IWS.Register(SiteSearch);
            }
            Initialize(aPageURL, aReadSite) {
                for (const xSlot of document.querySelectorAll('.IntraWeb[data-class="SiteSearch"]')) {
                    const xDomain = xSlot.getAttribute('data-domain') || '';
                    xSlot.replaceChildren();
                    if (!/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/i.test(xDomain)) {
                        console.warn('Use the published site domain for IWS SiteSearch.');
                        continue;
                    }
                    const xForm = document.createElement('form');
                    xForm.className = 'IwsSiteSearch';
                    xForm.setAttribute('role', 'search');
                    xForm.action = 'https://www.google.com/search';
                    xForm.method = 'get';
                    const xLabel = document.createElement('label');
                    xLabel.textContent = xSlot.getAttribute('data-label') || 'Search the published site with Google';
                    const xInput = document.createElement('input');
                    xInput.type = 'search';
                    xInput.required = true;
                    xLabel.appendChild(xInput);
                    xForm.appendChild(xLabel);
                    const xQuery = document.createElement('input');
                    xQuery.type = 'hidden';
                    xQuery.name = 'q';
                    xForm.appendChild(xQuery);
                    const xButton = document.createElement('button');
                    xButton.type = 'submit';
                    xButton.textContent = xSlot.getAttribute('data-button-label') || 'Search';
                    xForm.appendChild(xButton);
                    xForm.addEventListener('submit', aEvent => {
                        if (!xInput.value.trim())
                            aEvent.preventDefault();
                        xQuery.value = 'site:' + xDomain + ' ' + xInput.value.trim();
                    });
                    xSlot.appendChild(xForm);
                }
            }
        }
        IWS.SiteSearch = SiteSearch;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=SiteSearch.js.map