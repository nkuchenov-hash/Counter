"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class TableOfContents extends IWS.Handler {
            static {
                IWS.Register(TableOfContents);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="TableOfContents"]');
                for (const xSlot of xSlots) {
                    try {
                        const xTarget = xSlot.getAttribute('data-target');
                        const xRoot = xTarget ? document.getElementById(xTarget) : document.querySelector('.IntraWeb:not([data-class])');
                        if (!xRoot)
                            throw Error('The table of contents target was not found.');
                        const xLevels = (xSlot.getAttribute('data-levels') || '2,3,4').split(',').map(aValue => aValue.trim());
                        if (xLevels.some(aValue => !/^[1-6]$/.test(aValue)))
                            throw Error('Use heading levels from 1 to 6, separated by commas.');
                        const xHeadings = Array.from(xRoot.querySelectorAll('h1, h2, h3, h4, h5, h6'))
                            .filter(aHeading => xLevels.includes(aHeading.tagName.slice(1))
                            && !aHeading.closest('.IntraWeb[data-class], [hidden], [aria-hidden="true"]')
                            && aHeading.textContent.trim());
                        if (!xHeadings.length) {
                            xSlot.replaceChildren();
                            continue;
                        }
                        xSlot.replaceChildren(this.Render(xSlot, xHeadings));
                    }
                    catch (xError) {
                        console.warn('Could not render the IWS table of contents.', xError);
                    }
                }
            }
            HeadingID(aHeading) {
                if (aHeading.id)
                    return aHeading.id;
                const xStem = aHeading.textContent.trim().toLowerCase().replace(/\s+/g, '-')
                    .replace(/[^\p{L}\p{N}_-]/gu, '') || 'section';
                let xID = xStem;
                let xNumber = 2;
                while (document.getElementById(xID))
                    xID = xStem + '-' + xNumber++;
                aHeading.id = xID;
                return xID;
            }
            Render(aSlot, aHeadings) {
                const xNav = document.createElement('nav');
                xNav.className = 'IwsTableOfContents';
                xNav.setAttribute('aria-label', aSlot.getAttribute('data-label') || 'Table of contents');
                const xRootList = document.createElement('ul');
                xNav.appendChild(xRootList);
                const xLevels = [];
                const xParents = [];
                for (const xHeading of aHeadings) {
                    const xLevel = Number(xHeading.tagName.slice(1));
                    while (xLevels.length && xLevels.at(-1) >= xLevel) {
                        xLevels.pop();
                        xParents.pop();
                    }
                    let xList = xRootList;
                    if (xParents.length) {
                        const xParent = xParents.at(-1);
                        xList = xParent.querySelector(':scope > ul');
                        if (!xList) {
                            xList = document.createElement('ul');
                            xParent.appendChild(xList);
                        }
                    }
                    const xItem = document.createElement('li');
                    const xLink = document.createElement('a');
                    const xURL = new window.URL(window.location.href);
                    xURL.hash = this.HeadingID(xHeading);
                    xLink.href = xURL.href;
                    xLink.textContent = xHeading.textContent.trim();
                    xItem.appendChild(xLink);
                    xList.appendChild(xItem);
                    xLevels.push(xLevel);
                    xParents.push(xItem);
                }
                return xNav;
            }
        }
        IWS.TableOfContents = TableOfContents;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=TableOfContents.js.map