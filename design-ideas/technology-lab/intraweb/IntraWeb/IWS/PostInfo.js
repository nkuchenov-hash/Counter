"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class PostInfo extends IWS.PostHandler {
            static {
                IWS.Register(PostInfo);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="PostInfo"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xCurrent = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                const xPost = this.ReadPosts(xSite._Pages, false).find(aPost => aPost._Path === xCurrent);
                for (const xSlot of xSlots) {
                    xSlot.replaceChildren();
                    if (!xPost)
                        continue;
                    const xContent = document.createElement('div');
                    xContent.className = 'IwsPostInfo';
                    const xFields = (xSlot.getAttribute('data-fields') || 'Date,Author,Categories').split(',').map(aField => aField.trim());
                    for (const xField of new Set(xFields)) {
                        if (xField === 'Date' && xPost._Date) {
                            const xTime = document.createElement('time');
                            xTime.dateTime = xPost._Date;
                            xTime.textContent = xPost._Date;
                            xContent.appendChild(xTime);
                        }
                        else if (xField === 'Author' && xPost._Author) {
                            const xAuthor = (xSlot.getAttribute('data-link-author') === 'true'
                                ? this.TermLink(xSlot, xSite, xField, xPost._Author) : null) || document.createElement('span');
                            xAuthor.className = 'IwsPostAuthor';
                            xAuthor.textContent = xPost._Author;
                            xContent.appendChild(xAuthor);
                        }
                        else if (xField === 'Categories' || xField === 'Tags') {
                            const xValues = xField === 'Tags' ? xPost._Tags : xPost._Categories;
                            const xList = document.createElement('ul');
                            xList.setAttribute('aria-label', xField);
                            for (const xValue of new Set(xValues.filter(aValue => aValue.trim()))) {
                                const xItem = document.createElement('li');
                                const xLink = this.TermLink(xSlot, xSite, xField, xValue);
                                if (xLink)
                                    xItem.appendChild(xLink);
                                else
                                    xItem.textContent = xValue;
                                xList.appendChild(xItem);
                            }
                            if (xList.childElementCount)
                                xContent.appendChild(xList);
                        }
                    }
                    if (xContent.childElementCount)
                        xSlot.appendChild(xContent);
                }
            }
            TermLink(aSlot, aSite, aField, aValue) {
                const xPath = aSlot.getAttribute('data-list-page');
                if (!xPath || !/\.iwml$/i.test(xPath) || /[\\?#]/.test(xPath)
                    || xPath.split('/').some(aPart => !aPart || aPart === '.' || aPart === '..')
                    || !aSite._Pages.some(aPage => aPage && typeof aPage === 'object' && 'Path' in aPage && aPage.Path === xPath))
                    return null;
                try {
                    const xURL = new window.URL(IWS.PageURL(xPath, aSite._Root));
                    const xNames = new Map([['Tags', 'tag'], ['Author', 'author'], ['Categories', 'category']]);
                    const xName = xNames.get(aField);
                    if (!xName)
                        return null;
                    const xParameter = IWS.QueryParameter(aSlot, 'data-' + xName + '-param', xName);
                    xURL.searchParams.set(xParameter, aValue);
                    xURL.hash = aSlot.getAttribute('data-list') || '';
                    const xLink = document.createElement('a');
                    xLink.href = xURL.href;
                    xLink.textContent = aValue;
                    return xLink;
                }
                catch (xError) {
                    console.warn('Could not build an IWS post filter link.', xError);
                    return null;
                }
            }
        }
        IWS.PostInfo = PostInfo;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=PostInfo.js.map