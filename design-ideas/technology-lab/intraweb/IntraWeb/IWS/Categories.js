"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class Categories extends IWS.PostFilter {
            _ClassName = 'IwsCategories';
            _Label = 'Categories';
            _AllLabel = 'All categories';
            static {
                IWS.Register(Categories);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="Categories"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPosts = this.ReadPosts(xSite._Pages);
                for (const xSlot of xSlots) {
                    try {
                        const xList = this.FindList(xSlot);
                        const xSelection = this.FilterPosts(xList, xPosts, 'Category');
                        const xEntries = new Map();
                        for (const xPost of xSelection) {
                            for (const xCategory of new Set(xPost._Categories.filter(aValue => aValue.trim()))) {
                                xEntries.set(xCategory, (xEntries.get(xCategory) || 0) + 1);
                            }
                        }
                        this.RenderFilters(xSlot, xList, xEntries, IWS.QueryParameter(xList, 'data-category-param', 'category'), xSelection.length);
                    }
                    catch (xError) {
                        console.warn('Could not render IWS categories.', xError);
                    }
                }
            }
        }
        IWS.Categories = Categories;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Categories.js.map