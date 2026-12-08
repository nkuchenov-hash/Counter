"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class MenuItem {
            _Path;
            _Title;
            _Order = 0;
            _URL = '';
            _Children = [];
            constructor(aPath, aTitle) {
                this._Path = aPath;
                this._Title = aTitle;
            }
        }
        class Menu extends IWS.Handler {
            _Name = 'Menu';
            _Label = 'Site navigation';
            static {
                IWS.Register(Menu);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="' + this._Name + '"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xCurrent = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                for (const xSlot of xSlots) {
                    try {
                        const xDepth = xSlot.getAttribute('data-depth') || '8';
                        if (!/^[1-9]\d*$/.test(xDepth) || !Number.isSafeInteger(Number(xDepth)))
                            throw Error('Use a positive integer for data-depth.');
                        const xMenu = xSlot.getAttribute('data-menu');
                        const xExclude = xSlot.getAttribute('data-exclude-current');
                        if (xExclude !== null && xExclude !== 'true' && xExclude !== 'false')
                            throw Error('Use true or false for data-exclude-current.');
                        const xItems = xMenu === null
                            ? this.ReadItems(xSite._Pages, (xSlot.getAttribute('data-path') || '').replace(/^\/+|\/+$/g, ''), xExclude === 'true' ? xCurrent : '')
                            : this.ReadMenu(xSite, xMenu);
                        const xNav = document.createElement('nav');
                        xNav.className = 'Iws' + this._Name;
                        xNav.setAttribute('aria-label', xSlot.getAttribute('data-label') || this._Label);
                        xNav.appendChild(this.RenderList(xItems, xSite._Root, xCurrent, Number(xDepth)));
                        xSlot.replaceChildren(xNav);
                    }
                    catch (xError) {
                        console.warn('Could not render IWS ' + this._Name + '.', xError);
                    }
                }
            }
            ReadMenu(aSite, aName) {
                if (!aSite._Menus.has(aName))
                    throw Error('The named menu was not found.');
                return this.ReadEntries(aSite._Menus.get(aName), aSite._Pages, 0);
            }
            ReadEntries(aEntries, aPages, aDepth) {
                if (!Array.isArray(aEntries) || aDepth > 16)
                    throw Error('Use a menu array with at most 16 nested groups.');
                const xItems = [];
                for (const xEntry of aEntries) {
                    if (!xEntry || typeof xEntry !== 'object')
                        throw Error('Use objects for menu entries.');
                    let xTitle = 'Title' in xEntry && typeof xEntry.Title === 'string' ? xEntry.Title : '';
                    let xPath = '';
                    let xURL = '';
                    if ('Path' in xEntry) {
                        if (typeof xEntry.Path !== 'string')
                            throw Error('Use a page path for the menu entry.');
                        const xPage = aPages.find(aPage => aPage && typeof aPage === 'object'
                            && 'Path' in aPage && aPage.Path === xEntry.Path);
                        if (!xPage || typeof xPage !== 'object' || !('Title' in xPage) || typeof xPage.Title !== 'string')
                            continue;
                        if ('Menu' in xPage && xPage.Menu === false)
                            continue;
                        xPath = xEntry.Path;
                        if (!/\.iwml$/i.test(xPath) || /[\\?#]/.test(xPath)
                            || xPath.split('/').some(aPart => !aPart || aPart === '.' || aPart === '..'))
                            continue;
                        xTitle = this.ReadTitle(xPage, xTitle || xPage.Title);
                    }
                    else if ('URL' in xEntry) {
                        if (typeof xEntry.URL !== 'string')
                            throw Error('Use an absolute HTTP or HTTPS menu URL.');
                        const xTarget = new window.URL(xEntry.URL);
                        if (!['http:', 'https:'].includes(xTarget.protocol) || xTarget.username || xTarget.password)
                            throw Error('Use an absolute HTTP or HTTPS menu URL.');
                        xURL = xTarget.href;
                    }
                    if (!xTitle.trim())
                        throw Error('Enter a title for menu groups and external links.');
                    const xItem = new MenuItem(xPath, xTitle);
                    xItem._URL = xURL;
                    if ('Children' in xEntry)
                        xItem._Children = this.ReadEntries(xEntry.Children, aPages, aDepth + 1);
                    if (xPath || xURL || xItem._Children.length)
                        xItems.push(xItem);
                }
                return xItems;
            }
            ReadItems(aPages, aFolder, aExclude = '') {
                const xItems = new Map();
                for (const xPage of aPages) {
                    if (!xPage || typeof xPage !== 'object'
                        || !('Path' in xPage) || typeof xPage.Path !== 'string'
                        || !('Title' in xPage) || typeof xPage.Title !== 'string'
                        || xPage.Path === aExclude
                        || !this.IsVisible(xPage))
                        continue;
                    if (!/\.iwml$/i.test(xPage.Path) || /[\\?#]/.test(xPage.Path)
                        || xPage.Path.split('/').some(aPart => !aPart || aPart === '.' || aPart === '..')
                        || (aFolder && !xPage.Path.startsWith(aFolder + '/')))
                        continue;
                    const xTitle = this.ReadTitle(xPage, xPage.Title);
                    const xItem = new MenuItem(xPage.Path, xTitle.trim() || xPage.Path.split('/').at(-1).slice(0, -5));
                    if ('Order' in xPage && Number.isSafeInteger(xPage.Order))
                        xItem._Order = Number(xPage.Order);
                    xItems.set(xItem._Path, xItem);
                }
                const xRoots = [];
                for (const xItem of xItems.values()) {
                    const xParts = xItem._Path.split('/');
                    xParts.pop();
                    let xParent;
                    while (xParts.length) {
                        const xPath = xParts.join('/') + '/Index.iwml';
                        if (xPath !== xItem._Path && xItems.has(xPath)) {
                            xParent = xItems.get(xPath);
                            break;
                        }
                        xParts.pop();
                    }
                    if (xParent)
                        xParent._Children.push(xItem);
                    else
                        xRoots.push(xItem);
                }
                this.Sort(xRoots);
                return xRoots;
            }
            IsVisible(aPage) {
                return !('Menu' in aPage && aPage.Menu === false) && !('Type' in aPage && aPage.Type === 'Post');
            }
            ReadTitle(aPage, aDefault) {
                return 'MenuTitle' in aPage && typeof aPage.MenuTitle === 'string' ? aPage.MenuTitle : aDefault;
            }
            Sort(aItems) {
                aItems.sort((aLeft, aRight) => aLeft._Order - aRight._Order
                    || Number(aRight._Path === 'Index.iwml') - Number(aLeft._Path === 'Index.iwml')
                    || aLeft._Title.localeCompare(aRight._Title) || aLeft._Path.localeCompare(aRight._Path));
                for (const xItem of aItems)
                    this.Sort(xItem._Children);
            }
            RenderList(aItems, aRoot, aCurrent, aDepth) {
                const xList = document.createElement('ul');
                for (const xItem of aItems) {
                    const xElement = document.createElement('li');
                    if (!xItem._Path && !xItem._URL && aDepth > 1) {
                        const xGroup = document.createElement('details');
                        const xSummary = document.createElement('summary');
                        xSummary.textContent = xItem._Title;
                        xGroup.appendChild(xSummary);
                        xGroup.appendChild(this.RenderList(xItem._Children, aRoot, aCurrent, aDepth - 1));
                        xElement.appendChild(xGroup);
                        if (this.Contains(xItem, aCurrent))
                            xElement.dataset.active = 'true';
                        xList.appendChild(xElement);
                        continue;
                    }
                    const xLink = document.createElement(xItem._Path || xItem._URL ? 'a' : 'span');
                    if (xItem._Path || xItem._URL)
                        xLink.setAttribute('href', xItem._URL || IWS.PageURL(xItem._Path, aRoot));
                    xLink.textContent = xItem._Title;
                    if (xItem._Path === aCurrent)
                        xLink.setAttribute('aria-current', 'page');
                    if (this.Contains(xItem, aCurrent))
                        xElement.dataset.active = 'true';
                    xElement.appendChild(xLink);
                    if (aDepth > 1 && xItem._Children.length) {
                        xElement.appendChild(this.RenderList(xItem._Children, aRoot, aCurrent, aDepth - 1));
                    }
                    xList.appendChild(xElement);
                }
                return xList;
            }
            Contains(aItem, aPath) {
                return !!aItem._Path && aItem._Path === aPath || aItem._Children.some(aChild => this.Contains(aChild, aPath));
            }
        }
        IWS.Menu = Menu;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Menu.js.map