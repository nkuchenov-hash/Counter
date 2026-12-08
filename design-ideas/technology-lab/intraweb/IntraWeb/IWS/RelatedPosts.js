"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class RelatedPosts extends IWS.PostList {
            static {
                IWS.Register(RelatedPosts);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="RelatedPosts"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPath = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                const xCurrent = this.ReadPosts(xSite._Pages, false).find(aPost => aPost._Path === xPath);
                const xPosts = this.ReadPosts(xSite._Pages);
                for (const xSlot of xSlots) {
                    try {
                        const xSelection = xCurrent ? this.SelectRelated(xSlot, xCurrent, xPosts) : [];
                        if (xSelection.length)
                            this.Render(xSlot, xSelection, xSite._Root);
                        else
                            xSlot.replaceChildren();
                    }
                    catch (xError) {
                        console.warn('Could not render IWS related posts.', xError);
                    }
                }
            }
            SelectRelated(aSlot, aCurrent, aPosts) {
                const xMatch = aSlot.getAttribute('data-match') || 'Both';
                if (!['Both', 'Categories', 'Tags'].includes(xMatch))
                    throw Error('Use Both, Categories or Tags for data-match.');
                const xCount = aSlot.getAttribute('data-count') ?? '5';
                if (!/^\d+$/.test(xCount) || !Number.isSafeInteger(Number(xCount)))
                    throw Error('Use a non-negative integer for data-count.');
                const xCategories = new Set(aCurrent._Categories.filter(aValue => aValue.trim()));
                const xTags = new Set(aCurrent._Tags);
                const xScores = new Map();
                for (const xPost of this.FilterPosts(aSlot, aPosts)) {
                    if (xPost._Path === aCurrent._Path)
                        continue;
                    let xScore = 0;
                    if (xMatch !== 'Tags') {
                        for (const xCategory of new Set(xPost._Categories))
                            if (xCategories.has(xCategory))
                                xScore++;
                    }
                    if (xMatch !== 'Categories') {
                        for (const xTag of new Set(xPost._Tags))
                            if (xTags.has(xTag))
                                xScore++;
                    }
                    if (xScore)
                        xScores.set(xPost, xScore);
                }
                return Array.from(xScores.keys()).sort((aLeft, aRight) => xScores.get(aRight) - xScores.get(aLeft) || aRight._Date.localeCompare(aLeft._Date)
                    || aLeft._Order - aRight._Order || aLeft._Path.localeCompare(aRight._Path)).slice(0, Number(xCount));
            }
        }
        IWS.RelatedPosts = RelatedPosts;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=RelatedPosts.js.map