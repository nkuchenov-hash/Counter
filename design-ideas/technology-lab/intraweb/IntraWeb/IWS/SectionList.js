"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class SectionPage {
            _Path;
            _Title;
            _Description = '';
            _Image = '';
            _Order = 0;
            constructor(aPath, aTitle) {
                this._Path = aPath;
                this._Title = aTitle;
            }
        }
        class SectionList extends IWS.Handler {
            static {
                IWS.Register(SectionList);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="SectionList"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                for (const xSlot of xSlots) {
                    try {
                        if (!xSite)
                            throw Error('The CMS site map could not be loaded.');
                        const xCurrent = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                        const xDefault = xCurrent.includes('/') ? xCurrent.slice(0, xCurrent.lastIndexOf('/')) : '';
                        const xFolder = (xSlot.getAttribute('data-path') ?? xDefault).replace(/^\/+|\/+$/g, '');
                        if (/[\\?#]/.test(xFolder) || (xFolder && xFolder.split('/').some(aPart => !aPart || aPart === '.' || aPart === '..')))
                            throw Error('Use a site-relative folder for data-path.');
                        const xDepth = xSlot.getAttribute('data-depth') || '1';
                        if (!/^[1-9]\d*$/.test(xDepth) || !Number.isSafeInteger(Number(xDepth)))
                            throw Error('Use a positive integer for data-depth.');
                        const xSort = xSlot.getAttribute('data-sort') || 'Order';
                        const xOrder = xSlot.getAttribute('data-order') || 'Ascending';
                        if (!['Order', 'Title'].includes(xSort) || !['Ascending', 'Descending'].includes(xOrder))
                            throw Error('Use Order or Title for data-sort and Ascending or Descending for data-order.');
                        let xPages = this.ReadPages(xSite._Pages, xFolder, xCurrent, Number(xDepth));
                        xPages.sort((aLeft, aRight) => {
                            let xResult = xSort === 'Title' ? aLeft._Title.localeCompare(aRight._Title) : aLeft._Order - aRight._Order;
                            if (xOrder === 'Descending')
                                xResult = -xResult;
                            return xResult || aLeft._Title.localeCompare(aRight._Title) || aLeft._Path.localeCompare(aRight._Path);
                        });
                        const xCount = xSlot.getAttribute('data-count');
                        if (xCount !== null) {
                            if (!/^\d+$/.test(xCount) || !Number.isSafeInteger(Number(xCount)))
                                throw Error('Use a non-negative integer for data-count.');
                            xPages = xPages.slice(0, Number(xCount));
                        }
                        this.Render(xSlot, xPages, xSite._Root);
                    }
                    catch (xError) {
                        console.warn('Could not render an IWS section list.', xError);
                    }
                }
            }
            ReadPages(aPages, aFolder, aCurrent, aDepth) {
                const xPages = new Map();
                const xPrefix = aFolder ? aFolder + '/' : '';
                for (const xPage of aPages) {
                    if (!xPage || typeof xPage !== 'object'
                        || !('Path' in xPage) || typeof xPage.Path !== 'string'
                        || !('Title' in xPage) || typeof xPage.Title !== 'string' || !xPage.Title.trim()
                        || ('Type' in xPage && xPage.Type === 'Post')
                        || ('SectionList' in xPage && xPage.SectionList === false))
                        continue;
                    if (!/\.iwml$/i.test(xPage.Path) || /[\\?#]/.test(xPage.Path)
                        || xPage.Path.split('/').some(aPart => !aPart || aPart === '.' || aPart === '..')
                        || !xPage.Path.startsWith(xPrefix) || xPage.Path === aCurrent)
                        continue;
                    const xParts = xPage.Path.slice(xPrefix.length).split('/');
                    const xDepth = xParts.length - Number(xParts.at(-1).toLowerCase() === 'index.iwml');
                    if (!xDepth || xDepth > aDepth)
                        continue;
                    const xItem = new SectionPage(xPage.Path, xPage.Title);
                    if ('Description' in xPage && typeof xPage.Description === 'string')
                        xItem._Description = xPage.Description;
                    if ('Image' in xPage && typeof xPage.Image === 'string')
                        xItem._Image = xPage.Image;
                    if ('Order' in xPage && Number.isSafeInteger(xPage.Order))
                        xItem._Order = Number(xPage.Order);
                    xPages.set(xItem._Path, xItem);
                }
                return Array.from(xPages.values());
            }
            Render(aSlot, aPages, aRoot) {
                const xList = document.createElement('div');
                xList.className = 'IwsSectionList';
                for (const xPage of aPages) {
                    const xArticle = document.createElement('article');
                    xArticle.className = 'IwsSection';
                    if (xPage._Image)
                        IWS.AppendImage(xArticle, xPage._Image, aRoot, 'IwsSectionImage');
                    const xHeading = document.createElement('h2');
                    const xLink = document.createElement('a');
                    xLink.href = IWS.PageURL(xPage._Path, aRoot);
                    xLink.textContent = xPage._Title;
                    xHeading.appendChild(xLink);
                    xArticle.appendChild(xHeading);
                    if (xPage._Description) {
                        const xDescription = document.createElement('p');
                        xDescription.textContent = xPage._Description;
                        xArticle.appendChild(xDescription);
                    }
                    xList.appendChild(xArticle);
                }
                if (!aPages.length)
                    xList.textContent = 'No pages to display.';
                aSlot.replaceChildren(xList);
            }
        }
        IWS.SectionList = SectionList;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=SectionList.js.map