"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class Post {
            _Path;
            _Title;
            _Date;
            _Description = '';
            _Author = '';
            _Image = '';
            _Categories = [];
            _Tags = [];
            _Order = 0;
            constructor(aPath, aTitle, aDate) {
                this._Path = aPath;
                this._Title = aTitle;
                this._Date = aDate;
            }
        }
        IWS.Post = Post;
        class PostHandler extends IWS.Handler {
            ReadPosts(aPages, aRequireDate = true) {
                const xPosts = [];
                for (const xPage of aPages) {
                    if (!xPage || typeof xPage !== 'object'
                        || !('Type' in xPage) || xPage.Type !== 'Post'
                        || !('Path' in xPage) || typeof xPage.Path !== 'string'
                        || !('Title' in xPage) || typeof xPage.Title !== 'string')
                        continue;
                    if (!xPage.Title.trim() || !/\.iwml$/i.test(xPage.Path)
                        || /[\\?#]/.test(xPage.Path)
                        || xPage.Path.split('/').some(aPart => !aPart || aPart === '.' || aPart === '..'))
                        continue;
                    let xDateText = 'Date' in xPage && typeof xPage.Date === 'string' ? xPage.Date : '';
                    const xDate = new Date(xDateText + 'T00:00:00Z');
                    if (!/^\d{4}-\d{2}-\d{2}$/.test(xDateText) || Number.isNaN(xDate.getTime())
                        || xDate.toISOString().slice(0, 10) !== xDateText)
                        xDateText = '';
                    if (aRequireDate && !xDateText)
                        continue;
                    const xPost = new Post(xPage.Path, xPage.Title, xDateText);
                    if ('Author' in xPage && typeof xPage.Author === 'string')
                        xPost._Author = xPage.Author;
                    if ('Description' in xPage && typeof xPage.Description === 'string') {
                        xPost._Description = xPage.Description;
                    }
                    if ('Image' in xPage && typeof xPage.Image === 'string')
                        xPost._Image = xPage.Image;
                    if ('Categories' in xPage && Array.isArray(xPage.Categories)) {
                        xPost._Categories = xPage.Categories.filter(aCategory => typeof aCategory === 'string');
                    }
                    if ('Tags' in xPage && Array.isArray(xPage.Tags)) {
                        xPost._Tags = xPage.Tags.filter(aTag => typeof aTag === 'string' && aTag.trim());
                    }
                    if ('Order' in xPage && Number.isSafeInteger(xPage.Order))
                        xPost._Order = Number(xPage.Order);
                    xPosts.push(xPost);
                }
                return xPosts;
            }
            FilterPosts(aSlot, aPosts, aSkipFilter = '') {
                const xPath = (aSlot.getAttribute('data-path') || '').replace(/^\/+|\/+$/g, '');
                const xCategory = aSlot.getAttribute('data-category');
                const xTag = aSlot.getAttribute('data-tag');
                const xAuthor = aSlot.getAttribute('data-author');
                let xQueryCategory = '';
                let xQueryTag = '';
                let xQueryAuthor = '';
                let xArchive = '';
                const xEnabled = aSlot.getAttribute('data-query-filters');
                if (xEnabled !== null && xEnabled !== 'true' && xEnabled !== 'false')
                    throw Error('Use true or false for data-query-filters.');
                if (xEnabled === 'true') {
                    const xCategoryParameter = IWS.QueryParameter(aSlot, 'data-category-param', 'category');
                    const xArchiveParameter = IWS.QueryParameter(aSlot, 'data-archive-param', 'archive');
                    const xPageParameter = IWS.QueryParameter(aSlot, 'data-page-param', 'page');
                    const xTagParameter = IWS.QueryParameter(aSlot, 'data-tag-param', 'tag');
                    const xAuthorParameter = IWS.QueryParameter(aSlot, 'data-author-param', 'author');
                    if (new Set([xCategoryParameter, xArchiveParameter, xPageParameter, xTagParameter, xAuthorParameter]).size !== 5)
                        throw Error('Use different query parameters for category, archive, tag, author and page.');
                    const xQuery = new window.URL(window.location.href).searchParams;
                    if (aSkipFilter !== 'Category')
                        xQueryCategory = xQuery.get(xCategoryParameter) || '';
                    xQueryAuthor = xQuery.get(xAuthorParameter) || '';
                    if (aSkipFilter !== 'Archive')
                        xArchive = xQuery.get(xArchiveParameter) || '';
                    if (aSkipFilter !== 'Tag')
                        xQueryTag = xQuery.get(xTagParameter) || '';
                    if (xArchive && !/^\d{4}(?:-(?:0[1-9]|1[0-2]))?$/.test(xArchive))
                        return [];
                }
                return aPosts.filter(aPost => (!xPath || aPost._Path.startsWith(xPath + '/'))
                    && (!xCategory || aPost._Categories.includes(xCategory))
                    && (!xQueryCategory || aPost._Categories.includes(xQueryCategory))
                    && (!xAuthor || aPost._Author === xAuthor)
                    && (!xQueryAuthor || aPost._Author === xQueryAuthor)
                    && (!xTag || aPost._Tags.includes(xTag))
                    && (!xQueryTag || aPost._Tags.includes(xQueryTag))
                    && (!xArchive || aPost._Date.startsWith(xArchive)));
            }
            SelectPosts(aSlot, aPosts) {
                let xPosts = this.FilterPosts(aSlot, aPosts);
                const xSort = aSlot.getAttribute('data-sort') || 'Date';
                const xOrder = aSlot.getAttribute('data-order') || 'Descending';
                if (xSort !== 'Date' && xSort !== 'Title')
                    throw Error('Use Date or Title for data-sort.');
                if (xOrder !== 'Ascending' && xOrder !== 'Descending') {
                    throw Error('Use Ascending or Descending for data-order.');
                }
                xPosts.sort((aLeft, aRight) => {
                    let xResult = xSort === 'Title'
                        ? aLeft._Title.localeCompare(aRight._Title)
                        : aLeft._Date.localeCompare(aRight._Date);
                    if (xOrder === 'Descending')
                        xResult = -xResult;
                    return xResult || aLeft._Order - aRight._Order || aLeft._Path.localeCompare(aRight._Path);
                });
                const xCount = aSlot.getAttribute('data-count');
                if (xCount !== null) {
                    if (!/^\d+$/.test(xCount) || !Number.isSafeInteger(Number(xCount))) {
                        throw Error('Use a non-negative integer for data-count.');
                    }
                    xPosts = xPosts.slice(0, Number(xCount));
                }
                return xPosts;
            }
        }
        IWS.PostHandler = PostHandler;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Posts.js.map