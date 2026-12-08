"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class Archives extends IWS.PostFilter {
            _ClassName = 'IwsArchives';
            _Label = 'Archives';
            _AllLabel = 'All dates';
            _Descending = true;
            static {
                IWS.Register(Archives);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="Archives"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPosts = this.ReadPosts(xSite._Pages);
                for (const xSlot of xSlots) {
                    try {
                        const xPeriod = xSlot.getAttribute('data-period') || 'Month';
                        if (xPeriod !== 'Month' && xPeriod !== 'Year')
                            throw Error('Use Month or Year for data-period.');
                        const xList = this.FindList(xSlot);
                        const xSelection = this.FilterPosts(xList, xPosts, 'Archive');
                        const xEntries = new Map();
                        for (const xPost of xSelection) {
                            const xKey = xPost._Date.slice(0, xPeriod === 'Month' ? 7 : 4);
                            xEntries.set(xKey, (xEntries.get(xKey) || 0) + 1);
                        }
                        this.RenderFilters(xSlot, xList, xEntries, IWS.QueryParameter(xList, 'data-archive-param', 'archive'), xSelection.length);
                    }
                    catch (xError) {
                        console.warn('Could not render IWS archives.', xError);
                    }
                }
            }
        }
        IWS.Archives = Archives;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Archives.js.map