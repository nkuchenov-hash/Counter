"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class Tags extends IWS.PostFilter {
            _ClassName = 'IwsTags';
            _Label = 'Tags';
            _AllLabel = 'All tags';
            static {
                IWS.Register(Tags);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="Tags"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPosts = this.ReadPosts(xSite._Pages);
                for (const xSlot of xSlots) {
                    try {
                        const xList = this.FindList(xSlot);
                        const xSelection = this.FilterPosts(xList, xPosts, 'Tag');
                        const xEntries = new Map();
                        for (const xPost of xSelection) {
                            for (const xTag of new Set(xPost._Tags)) {
                                xEntries.set(xTag, (xEntries.get(xTag) || 0) + 1);
                            }
                        }
                        this.RenderFilters(xSlot, xList, xEntries, IWS.QueryParameter(xList, 'data-tag-param', 'tag'), xSelection.length);
                    }
                    catch (xError) {
                        console.warn('Could not render IWS tags.', xError);
                    }
                }
            }
        }
        IWS.Tags = Tags;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Tags.js.map