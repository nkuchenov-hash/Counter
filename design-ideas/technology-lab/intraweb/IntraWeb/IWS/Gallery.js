"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class Gallery extends IWS.Handler {
            static {
                IWS.Register(Gallery);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="Gallery"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPage = IWS.CurrentPage(aPageURL, xSite);
                if (!xPage || typeof xPage !== 'object' || !('Gallery' in xPage) || !Array.isArray(xPage.Gallery))
                    return;
                for (const xSlot of xSlots) {
                    const xGroup = xSlot.getAttribute('data-group');
                    const xContent = document.createDocumentFragment();
                    for (const xEntry of xPage.Gallery) {
                        if (!xEntry || typeof xEntry !== 'object' || typeof xEntry.Image !== 'string'
                            || typeof xEntry.Alt !== 'string' || (xGroup !== null && xEntry.Group !== xGroup))
                            continue;
                        const xURL = IWS.SiteAsset(xEntry.Image, xSite._Root);
                        if (!xURL)
                            continue;
                        const xCaption = typeof xEntry.Caption === 'string' ? xEntry.Caption : '';
                        xContent.appendChild(this.Figure(xURL.href, xEntry.Alt, xCaption));
                    }
                    xSlot.classList.add('IwsGallery');
                    xSlot.replaceChildren(xContent);
                }
            }
            Figure(aURL, aAlt, aCaption) {
                const xFigure = document.createElement('figure');
                const xImage = document.createElement('img');
                xImage.alt = aAlt;
                xImage.loading = 'lazy';
                xImage.src = aURL;
                const xLink = document.createElement('a');
                xLink.href = aURL;
                xLink.setAttribute('aria-label', 'Open image' + (aAlt || aCaption ? ': ' + (aAlt || aCaption) : ''));
                xLink.appendChild(xImage);
                xFigure.appendChild(xLink);
                const xDialog = document.createElement('dialog');
                if (typeof xDialog.showModal === 'function') {
                    xDialog.className = 'IwsGalleryDialog';
                    xDialog.setAttribute('aria-label', aAlt || aCaption || 'Image preview');
                    const xForm = document.createElement('form');
                    xForm.method = 'dialog';
                    const xClose = document.createElement('button');
                    xClose.textContent = 'Close';
                    xForm.appendChild(xClose);
                    xDialog.appendChild(xForm);
                    xLink.addEventListener('click', aEvent => {
                        if (aEvent.button || aEvent.ctrlKey || aEvent.metaKey || aEvent.shiftKey || aEvent.altKey)
                            return;
                        aEvent.preventDefault();
                        if (xDialog.open)
                            return;
                        if (!xDialog.querySelector('img'))
                            xDialog.appendChild(xImage.cloneNode(true));
                        xDialog.showModal();
                    });
                    xFigure.appendChild(xDialog);
                }
                if (aCaption) {
                    const xText = document.createElement('figcaption');
                    xText.textContent = aCaption;
                    xFigure.appendChild(xText);
                }
                return xFigure;
            }
        }
        IWS.Gallery = Gallery;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Gallery.js.map