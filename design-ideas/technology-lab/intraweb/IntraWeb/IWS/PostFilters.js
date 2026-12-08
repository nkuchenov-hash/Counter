"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class PostFilter extends IWS.PostHandler {
            _ClassName = '';
            _Label = '';
            _AllLabel = '';
            _Descending = false;
            FindList(aSlot) {
                const xList = document.getElementById(aSlot.getAttribute('data-list') || '');
                if (!xList?.classList.contains('IntraWeb') || xList.getAttribute('data-class') !== 'PostList') {
                    throw Error('Use data-list to select a PostList element by its ID.');
                }
                if (xList.getAttribute('data-query-filters') !== 'true')
                    throw Error('Enable data-query-filters on the target PostList.');
                return xList;
            }
            RenderFilters(aSlot, aList, aEntries, aParameter, aTotal) {
                const xNav = document.createElement('nav');
                xNav.className = this._ClassName + ' IwsPostFilters';
                xNav.setAttribute('aria-label', aSlot.getAttribute('data-label') || this._Label);
                const xList = document.createElement('ul');
                xNav.appendChild(xList);
                const xActive = new window.URL(window.location.href).searchParams.get(aParameter) || '';
                const xAddLink = (aValue, aCount) => {
                    const xURL = new window.URL(window.location.href);
                    if (aValue)
                        xURL.searchParams.set(aParameter, aValue);
                    else
                        xURL.searchParams.delete(aParameter);
                    xURL.searchParams.delete(IWS.QueryParameter(aList, 'data-page-param', 'page'));
                    xURL.hash = aList.id;
                    const xItem = document.createElement('li');
                    const xLink = document.createElement('a');
                    xLink.href = xURL.href;
                    xLink.textContent = (aValue || aSlot.getAttribute('data-all-label') || this._AllLabel) + ' (' + aCount + ')';
                    if (xActive === aValue)
                        xLink.setAttribute('aria-current', 'true');
                    xItem.appendChild(xLink);
                    xList.appendChild(xItem);
                };
                xAddLink('', aTotal);
                const xEntries = Array.from(aEntries).sort((aLeft, aRight) => this._Descending ? aRight[0].localeCompare(aLeft[0]) : aLeft[0].localeCompare(aRight[0]));
                for (const [xValue, xCount] of xEntries)
                    xAddLink(xValue, xCount);
                aSlot.replaceChildren(xNav);
            }
        }
        IWS.PostFilter = PostFilter;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=PostFilters.js.map