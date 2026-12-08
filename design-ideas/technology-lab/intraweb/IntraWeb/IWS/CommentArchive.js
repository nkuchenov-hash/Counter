"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class CommentArchive extends IWS.Handler {
            static {
                IWS.Register(CommentArchive);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlot = document.querySelector('.IntraWeb[data-class="CommentArchive"]');
                if (!xSlot)
                    return;
                xSlot.replaceChildren();
                xSlot.hidden = true;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPage = IWS.CurrentPage(aPageURL, xSite);
                if (!xPage || typeof xPage !== 'object' || !('Comments' in xPage) || !Array.isArray(xPage.Comments))
                    return;
                const xItems = new Map();
                const xList = document.createElement('ol');
                for (const xComment of xPage.Comments) {
                    if (!xComment || typeof xComment !== 'object' || !('Id' in xComment) || typeof xComment.Id !== 'string'
                        || !/^[1-9]\d*$/.test(xComment.Id) || xItems.has(xComment.Id)
                        || !('Author' in xComment) || typeof xComment.Author !== 'string' || !xComment.Author.trim()
                        || !('Text' in xComment) || typeof xComment.Text !== 'string' || !xComment.Text.trim()
                        || !('Date' in xComment) || typeof xComment.Date !== 'string'
                        || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(xComment.Date))
                        continue;
                    const xItem = document.createElement('li');
                    xItem.id = 'comment-' + xComment.Id;
                    const xAuthor = document.createElement('strong');
                    xAuthor.textContent = xComment.Author;
                    const xLink = document.createElement('a');
                    xLink.href = '#' + xItem.id;
                    const xTime = document.createElement('time');
                    xTime.dateTime = xComment.Date;
                    xTime.textContent = xComment.Date.slice(0, 10);
                    xLink.appendChild(xTime);
                    const xText = document.createElement('p');
                    xText.className = 'IwsCommentText';
                    xText.textContent = xComment.Text;
                    const xHeader = document.createElement('div');
                    xHeader.className = 'IwsCommentHeader';
                    xHeader.append(xAuthor, xLink);
                    xItem.append(xHeader, xText);
                    const xParent = 'Parent' in xComment && typeof xComment.Parent === 'string' ? xItems.get(xComment.Parent) : null;
                    if (xParent) {
                        let xReplies = xParent.querySelector('ol');
                        if (!xReplies) {
                            xReplies = document.createElement('ol');
                            xParent.appendChild(xReplies);
                        }
                        xReplies.appendChild(xItem);
                    }
                    else {
                        xList.appendChild(xItem);
                    }
                    xItems.set(xComment.Id, xItem);
                }
                if (!xItems.size)
                    return;
                const xHeading = document.createElement('h2');
                xHeading.textContent = 'Archived comments';
                xSlot.append(xHeading, xList);
                xSlot.hidden = false;
                const xHash = window.location.hash;
                const xTarget = xHash === '#comments' ? xSlot : xItems.get(xHash.replace(/^#comment-/, ''));
                if (xTarget)
                    window.requestAnimationFrame(() => {
                        if (window.location.hash === xHash)
                            xTarget.scrollIntoView({ behavior: 'instant', block: 'center' });
                    });
            }
        }
        IWS.CommentArchive = CommentArchive;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=CommentArchive.js.map