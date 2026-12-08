"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class PostNavigation extends IWS.PostHandler {
            static {
                IWS.Register(PostNavigation);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="PostNavigation"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xCurrent = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                const xPosts = this.ReadPosts(xSite._Pages);
                for (const xSlot of xSlots) {
                    const xSelection = this.FilterPosts(xSlot, xPosts);
                    xSelection.sort((aLeft, aRight) => aLeft._Date.localeCompare(aRight._Date)
                        || aLeft._Order - aRight._Order || aLeft._Path.localeCompare(aRight._Path));
                    const xIndex = xSelection.findIndex(aPost => aPost._Path === xCurrent);
                    xSlot.replaceChildren();
                    if (xIndex < 0)
                        continue;
                    const xNav = document.createElement('nav');
                    xNav.className = 'IwsPostNavigation';
                    xNav.setAttribute('aria-label', xSlot.getAttribute('data-label') || 'Post navigation');
                    if (xIndex > 0)
                        this.AddLink(xNav, xSelection[xIndex - 1], xSite._Root, 'prev', xSlot.getAttribute('data-previous-label') || 'Previous post');
                    if (xIndex + 1 < xSelection.length)
                        this.AddLink(xNav, xSelection[xIndex + 1], xSite._Root, 'next', xSlot.getAttribute('data-next-label') || 'Next post');
                    if (xNav.childElementCount)
                        xSlot.appendChild(xNav);
                }
            }
            AddLink(aParent, aPost, aRoot, aRelation, aLabel) {
                const xLink = document.createElement('a');
                xLink.href = IWS.PageURL(aPost._Path, aRoot);
                xLink.rel = aRelation;
                const xLabel = document.createElement('span');
                xLabel.textContent = aLabel;
                const xTitle = document.createElement('strong');
                xTitle.textContent = aPost._Title;
                xLink.append(xLabel, xTitle);
                aParent.appendChild(xLink);
            }
        }
        IWS.PostNavigation = PostNavigation;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=PostNavigation.js.map