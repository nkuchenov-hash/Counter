"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class PageSelection {
            _Size;
            _Number;
            _Count;
            _Parameter;
            constructor(aSize, aNumber, aCount, aParameter) {
                this._Size = aSize;
                this._Number = aNumber;
                this._Count = aCount;
                this._Parameter = aParameter;
            }
        }
        IWS.PageSelection = PageSelection;
        class Pagination extends IWS.PostHandler {
            static {
                IWS.Register(Pagination);
            }
            static Read(aList, aCount) {
                const xSize = aList.getAttribute('data-page-size');
                if (xSize === null)
                    return null;
                if (!/^[1-9]\d*$/.test(xSize) || !Number.isSafeInteger(Number(xSize)))
                    throw Error('Use a positive integer for data-page-size.');
                const xParameter = IWS.QueryParameter(aList, 'data-page-param', 'page');
                const xRequested = new window.URL(window.location.href).searchParams.get(xParameter) || '1';
                const xNumber = /^[1-9]\d*$/.test(xRequested) && Number.isSafeInteger(Number(xRequested)) ? Number(xRequested) : 1;
                const xCount = Math.max(1, Math.ceil(aCount / Number(xSize)));
                return new PageSelection(Number(xSize), Math.min(xNumber, xCount), xCount, xParameter);
            }
            Initialize(aPageURL, aReadSite) {
                const xLists = document.querySelectorAll('.IntraWeb[data-class="PostList"][data-page-size]');
                if (!xLists.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPosts = this.ReadPosts(xSite._Pages);
                for (const xList of xLists) {
                    try {
                        const xPage = Pagination.Read(xList, this.SelectPosts(xList, xPosts).length);
                        const xSlots = Array.from(document.querySelectorAll('.IntraWeb[data-class="Pagination"]'))
                            .filter(aSlot => xList.id && aSlot.getAttribute('data-list') === xList.id);
                        if (xSlots.length) {
                            for (const xSlot of xSlots) {
                                xSlot.replaceChildren();
                                if (xPage._Count > 1)
                                    xSlot.appendChild(this.Render(xList, xPage, xSlot.getAttribute('data-label') || 'Pagination'));
                            }
                        }
                        else {
                            for (const xOld of xList.querySelectorAll(':scope > .IwsPagination'))
                                xOld.remove();
                            if (xPage._Count > 1)
                                xList.appendChild(this.Render(xList, xPage, 'Pagination'));
                        }
                    }
                    catch (xError) {
                        console.warn('Could not render IWS pagination.', xError);
                    }
                }
            }
            Render(aList, aPage, aLabel) {
                const xNav = document.createElement('nav');
                xNav.className = 'IwsPagination';
                xNav.setAttribute('aria-label', aLabel);
                if (aPage._Number > 1)
                    this.AddLink(xNav, aList, aPage, aPage._Number - 1, 'Previous page', 'prev');
                const xNumbers = new Set([1, aPage._Count]);
                for (let xNumber = Math.max(1, aPage._Number - 2); xNumber <= Math.min(aPage._Count, aPage._Number + 2); xNumber++)
                    xNumbers.add(xNumber);
                let xPrevious = 0;
                for (const xNumber of Array.from(xNumbers).sort((aLeft, aRight) => aLeft - aRight)) {
                    if (xPrevious && xNumber > xPrevious + 1) {
                        const xGap = document.createElement('span');
                        xGap.textContent = '…';
                        xGap.setAttribute('aria-hidden', 'true');
                        xNav.appendChild(xGap);
                    }
                    this.AddLink(xNav, aList, aPage, xNumber, String(xNumber), '');
                    xPrevious = xNumber;
                }
                if (aPage._Number < aPage._Count)
                    this.AddLink(xNav, aList, aPage, aPage._Number + 1, 'Next page', 'next');
                return xNav;
            }
            AddLink(aParent, aList, aPage, aNumber, aTitle, aRelation) {
                const xURL = new window.URL(window.location.href);
                if (aNumber === 1)
                    xURL.searchParams.delete(aPage._Parameter);
                else
                    xURL.searchParams.set(aPage._Parameter, String(aNumber));
                if (aList.id)
                    xURL.hash = aList.id;
                const xLink = document.createElement('a');
                xLink.href = xURL.href;
                xLink.textContent = aTitle;
                if (aRelation)
                    xLink.rel = aRelation;
                else
                    xLink.setAttribute('aria-label', 'Page ' + aNumber);
                if (!aRelation && aNumber === aPage._Number)
                    xLink.setAttribute('aria-current', 'page');
                aParent.appendChild(xLink);
            }
        }
        IWS.Pagination = Pagination;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Pagination.js.map