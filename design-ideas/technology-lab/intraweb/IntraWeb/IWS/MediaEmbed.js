"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class MediaEmbed extends IWS.Handler {
            static {
                IWS.Register(MediaEmbed);
            }
            Initialize(aPageURL, aReadSite) {
                for (const xSlot of document.querySelectorAll('.IntraWeb[data-class="MediaEmbed"]')) {
                    if (xSlot.querySelector('.IwsMediaPlayer, .IwsMediaButton'))
                        continue;
                    const xLink = xSlot.querySelector('a[href]');
                    if (!xLink)
                        continue;
                    const xKind = xSlot.getAttribute('data-type') || 'YouTube';
                    const xTitle = xSlot.getAttribute('data-title') || xLink.textContent.trim() || 'Media';
                    if (xKind === 'Video' || xKind === 'Audio') {
                        const xSite = aReadSite();
                        const xURL = xSite && IWS.SiteAsset(xLink.href, xSite._Root);
                        if (!xURL)
                            continue;
                        const xPlayer = document.createElement(xKind === 'Video' ? 'video' : 'audio');
                        xPlayer.className = 'IwsMediaPlayer';
                        xPlayer.setAttribute('src', xURL.href);
                        xPlayer.controls = true;
                        xPlayer.preload = 'none';
                        xPlayer.style.maxWidth = '100%';
                        xPlayer.setAttribute('aria-label', xTitle);
                        xPlayer.addEventListener('error', () => { xPlayer.remove(); });
                        xSlot.appendChild(xPlayer);
                        continue;
                    }
                    if (xKind !== 'YouTube')
                        continue;
                    const xSource = this.YouTubeURL(new window.URL(xLink.href, window.location.href));
                    if (!xSource)
                        continue;
                    const xButton = document.createElement('button');
                    xButton.className = 'IwsMediaButton';
                    xButton.type = 'button';
                    xButton.textContent = 'Load player';
                    xButton.setAttribute('aria-label', 'Load player: ' + xTitle);
                    xButton.addEventListener('click', () => {
                        const xFrame = document.createElement('iframe');
                        xFrame.className = 'IwsMediaPlayer';
                        xFrame.title = xTitle;
                        xFrame.allowFullscreen = true;
                        xFrame.referrerPolicy = 'strict-origin-when-cross-origin';
                        xFrame.style.width = '100%';
                        xFrame.style.aspectRatio = '16 / 9';
                        xFrame.src = xSource;
                        xButton.replaceWith(xFrame);
                        xFrame.focus();
                    });
                    xSlot.appendChild(xButton);
                }
            }
            YouTubeURL(aURL) {
                if (aURL.protocol !== 'https:' || aURL.username || aURL.password || aURL.port)
                    return '';
                const xBase = 'https://www.youtube-nocookie.com/embed/';
                let xVideo = '';
                if (aURL.hostname === 'youtu.be')
                    xVideo = aURL.pathname.slice(1);
                if (aURL.hostname === 'www.youtube.com' || aURL.hostname === 'youtube.com') {
                    if (aURL.pathname === '/watch')
                        xVideo = aURL.searchParams.get('v') || '';
                    if (aURL.pathname === '/playlist') {
                        const xList = aURL.searchParams.get('list') || '';
                        if (/^[A-Za-z0-9_-]{1,128}$/.test(xList))
                            return xBase + 'videoseries?list=' + xList;
                    }
                }
                return /^[A-Za-z0-9_-]{11}$/.test(xVideo) ? xBase + xVideo : '';
            }
        }
        IWS.MediaEmbed = MediaEmbed;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=MediaEmbed.js.map