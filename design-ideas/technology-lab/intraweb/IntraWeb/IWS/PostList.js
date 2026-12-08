"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class PostList extends IWS.PostHandler {
            static {
                IWS.Register(PostList);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="PostList"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                const xPosts = xSite ? this.ReadPosts(xSite._Pages) : [];
                for (const xSlot of xSlots) {
                    try {
                        if (!xSite)
                            throw Error('The CMS site map could not be loaded.');
                        let xSelection = this.SelectPosts(xSlot, xPosts);
                        const xPage = IWS.Pagination.Read(xSlot, xSelection.length);
                        if (xPage)
                            xSelection = xSelection.slice((xPage._Number - 1) * xPage._Size, xPage._Number * xPage._Size);
                        this.Render(xSlot, xSelection, xSite._Root);
                    }
                    catch (xError) {
                        xSlot.textContent = 'Could not load posts.';
                        console.warn('Could not render an IWS post list.', xError);
                    }
                }
            }
            Render(aSlot, aPosts, aRoot) {
                const xContent = document.createDocumentFragment();
                for (const xPost of aPosts) {
                    const xArticle = document.createElement('article');
                    xArticle.className = 'IwsPost';
                    xContent.appendChild(xArticle);
                    if (xPost._Image)
                        this.RenderImage(xArticle, xPost._Image, aRoot);
                    const xTime = document.createElement('time');
                    xTime.dateTime = xPost._Date;
                    xTime.textContent = xPost._Date;
                    xArticle.appendChild(xTime);
                    const xHeading = document.createElement('h2');
                    const xLink = document.createElement('a');
                    xLink.href = IWS.PageURL(xPost._Path, aRoot);
                    xLink.textContent = xPost._Title;
                    xHeading.appendChild(xLink);
                    xArticle.appendChild(xHeading);
                    if (xPost._Description) {
                        const xDescription = document.createElement('p');
                        xDescription.textContent = xPost._Description;
                        xArticle.appendChild(xDescription);
                    }
                }
                if (!aPosts.length) {
                    const xEmpty = document.createElement('p');
                    xEmpty.textContent = 'No posts to display.';
                    xContent.appendChild(xEmpty);
                }
                aSlot.replaceChildren(xContent);
            }
            RenderImage(aArticle, aImage, aRoot) {
                IWS.AppendImage(aArticle, aImage, aRoot, 'IwsPostImage');
            }
        }
        IWS.PostList = PostList;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=PostList.js.map