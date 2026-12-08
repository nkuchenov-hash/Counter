"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class LocalSearch extends IWS.Handler {
            static {
                IWS.Register(LocalSearch);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="LocalSearch"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xURL = new window.URL(window.location.href);
                const xQuery = (xURL.searchParams.get('q') || '').slice(0, 200).trim();
                const xResults = xQuery ? this.Search(xSite, xQuery) : [];
                for (const xSlot of xSlots) {
                    const xForm = document.createElement('form');
                    xForm.setAttribute('role', 'search');
                    xForm.method = 'get';
                    xForm.action = xURL.pathname;
                    const xLabel = document.createElement('label');
                    xLabel.textContent = 'Search this site ';
                    const xInput = document.createElement('input');
                    xInput.name = 'q';
                    xInput.type = 'search';
                    xInput.maxLength = 200;
                    xInput.value = xQuery;
                    xLabel.appendChild(xInput);
                    const xButton = document.createElement('button');
                    xButton.textContent = 'Search';
                    xForm.append(xLabel, xButton);
                    const xStatus = document.createElement('p');
                    xStatus.textContent = !xQuery ? 'Enter a search term.'
                        : !xResults.length ? 'No results found.' : 'Results: ' + xResults.length;
                    xSlot.replaceChildren(xForm, xStatus);
                    if (xResults.length) {
                        const xList = document.createElement('ol');
                        xList.className = 'IwsSearchResults';
                        for (const xResult of xResults) {
                            const xItem = document.createElement('li');
                            const xLink = document.createElement('a');
                            xLink.href = IWS.PageURL(xResult.Path, xSite._Root);
                            xLink.textContent = xResult.Title;
                            xItem.appendChild(xLink);
                            if (xResult.Description) {
                                const xDescription = document.createElement('p');
                                xDescription.textContent = xResult.Description;
                                xItem.appendChild(xDescription);
                            }
                            xList.appendChild(xItem);
                        }
                        xSlot.appendChild(xList);
                    }
                }
            }
            Search(aSite, aQuery) {
                let xPages = aSite._Pages;
                try {
                    const xContents = Atozed.HTTP.Get(aSite._Root.href + '_IntraWeb/Search.json', false);
                    const xIndex = xContents === null ? null : JSON.parse(xContents);
                    if (Array.isArray(xIndex))
                        xPages = xIndex;
                }
                catch (xError) {
                    console.warn('Could not read the IWS search index.', xError);
                }
                const xTerms = this.Normalize(aQuery).split(/\s+/);
                const xResults = [];
                for (const xPage of xPages) {
                    if (!xPage || typeof xPage !== 'object' || !('Path' in xPage) || !IWS.IsPagePath(xPage.Path)
                        || !('Title' in xPage) || typeof xPage.Title !== 'string' || !xPage.Title.trim()
                        || ('Active' in xPage && xPage.Active === false) || ('NoIndex' in xPage && xPage.NoIndex === true)
                        || ('Search' in xPage && xPage.Search === false))
                        continue;
                    const xTitle = this.Normalize(xPage.Title);
                    const xDescription = 'Description' in xPage && typeof xPage.Description === 'string' ? xPage.Description : '';
                    const xCategories = 'Categories' in xPage && Array.isArray(xPage.Categories) ? xPage.Categories : [];
                    const xTags = 'Tags' in xPage && Array.isArray(xPage.Tags) ? xPage.Tags : [];
                    const xText = this.Normalize([xPage.Title, xDescription, ...xCategories, ...xTags]
                        .filter(aValue => typeof aValue === 'string').join(' '));
                    if (xTerms.every(aTerm => xText.includes(aTerm))) {
                        const xRank = xTerms.filter(aTerm => xTitle.includes(aTerm)).length;
                        xResults.push({ Path: xPage.Path, Title: xPage.Title, Description: xDescription, Rank: xRank });
                    }
                }
                return xResults.sort((aLeft, aRight) => aRight.Rank - aLeft.Rank
                    || aLeft.Title.localeCompare(aRight.Title) || aLeft.Path.localeCompare(aRight.Path));
            }
            Normalize(aText) {
                return aText.normalize('NFC').toLowerCase();
            }
        }
        IWS.LocalSearch = LocalSearch;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=LocalSearch.js.map