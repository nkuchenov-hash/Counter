"use strict";
var IntraWeb;
(function (IntraWeb) {
    IntraWeb.DesignerIsActive = false;
    class Loader {
        static LibPath = null;
        static Get(aURL) {
            let xReq = new XMLHttpRequest();
            xReq.open('GET', aURL, false);
            xReq.setRequestHeader('Cache-Control', 'no-cache');
            xReq.setRequestHeader('Pragma', 'no-cache');
            xReq.withCredentials = false;
            xReq.send(null);
            if (xReq.status / 100 !== 2)
                throw Error('HTTP error: ' + xReq.status + '<br>' + aURL + '<br><br>' + xReq.responseText);
            return xReq.responseText;
        }
        static _LoadedURLs = new Set();
        static LinkIsLoaded(aURL) {
            aURL = aURL.toLowerCase();
            if (!aURL.startsWith('https://') && !aURL.startsWith('http://'))
                throw Error('Load JS requires full a URL: ' + aURL);
            if (Loader._LoadedURLs.has(aURL))
                return true;
            Loader._LoadedURLs.add(aURL);
            return false;
        }
        static async LoadScriptsAsync(aBasePath, aURLs, aMustLoad = true) {
            return aURLs.reduce(async function (p, aURL) {
                await p;
                return await new Promise((resolve, reject) => {
                    const xScript = document.createElement('script');
                    xScript.src = aBasePath + aURL;
                    xScript.async = false;
                    xScript.onload = () => resolve();
                    xScript.onerror = () => {
                        if (aMustLoad)
                            reject(new Error('Failed: ' + aURL));
                        resolve();
                    };
                    document.head.appendChild(xScript);
                });
            }, Promise.resolve());
        }
        static JsURLs = {};
        static LoadJS(aID, aURL, aThrowOnError = true, aUseSourceMaps = false) {
            if (aID)
                aURL = this.CheckLoad(this.JsURLs, aID, aURL);
            if (!aURL)
                return true;
            if (this.LinkIsLoaded(aURL))
                return true;
            let xCode;
            const xHTTP = new Atozed.HTTP();
            xHTTP.ThrowOnError = aThrowOnError;
            xCode = xHTTP.Get(aURL);
            if (!xCode)
                return false;
            if (aUseSourceMaps) {
                const xParts = xCode.split('//# sourceMappingURL=');
                xCode = xParts[0] + '//# sourceMappingURL=' + aURL + '.map\n';
            }
            const xParts = xCode.split('//# sourceURL=');
            xCode = xParts[0] + '\n//# sourceURL=' + aURL + '\n';
            Loader.LoadJsFromString(xCode);
            return true;
        }
        static LoadJsFromString(aCode) {
            const xScript = document.createElement('script');
            xScript.type = 'text/javascript';
            xScript.text = aCode;
            document.head.appendChild(xScript);
            return xScript;
        }
        static CheckLoad(aURLs, aID, aURL) {
            const xProp = Atozed.ObjUtil.FindProp(aURLs, aID);
            if (xProp === null)
                return null;
            let xURL = '';
            if (xProp !== undefined) {
                const xType = Atozed.TypeOf(xProp);
                if (xType.IsString) {
                    xURL = xProp;
                }
                else if (xType.IsFunction) {
                    xURL = xProp(this);
                    if (xURL === null)
                        return null;
                }
                else {
                    throw Error('CheckLoad: Unknown property value encountered.');
                }
            }
            if (aURL)
                xURL = aURL;
            if (!xURL)
                throw Error('CheckLoad: Cannot find URL for ' + aID);
            aURLs[aID] = null;
            if (xURL === '*')
                return null;
            return xURL;
        }
        static CssURLs = {};
        static LoadCSS(aID, aURL, aMedia, aThrowIfNotExist = true) {
            if (aID)
                aURL = this.CheckLoad(this.CssURLs, aID, aURL);
            if (!aURL)
                return null;
            if (this.LinkIsLoaded(aURL))
                return null;
            const xLink = document.createElement('link');
            xLink.rel = 'stylesheet';
            xLink.href = aURL;
            if (aMedia)
                xLink.media = aMedia;
            document.head.appendChild(xLink);
            return xLink;
        }
        static LoadCssFromString(aCode) {
            const xStyle = document.createElement('style');
            xStyle.innerHTML = aCode;
            document.head.appendChild(xStyle);
            return xStyle;
        }
    }
    IntraWeb.Loader = Loader;
    class Params {
        AllowDocParams;
        JsData = null;
        JsQuery = null;
        UrlQuery = null;
        AsString(aName, aDefault = '', aDocPrefix = 'IW_') {
            aDocPrefix = aDocPrefix.toLowerCase();
            const xName = aName.toLowerCase();
            if (this.UrlQuery !== null && (this.AllowDocParams || aDocPrefix === '')) {
                for (const xParam of this.UrlQuery) {
                    if (xParam[0].toLowerCase() === aDocPrefix + xName) {
                        return decodeURIComponent(xParam[1]);
                    }
                }
            }
            for (const xParam of this.JsQuery) {
                if (xParam[0].toLowerCase() === xName) {
                    return decodeURIComponent(xParam[1]);
                }
            }
            for (const xKey in this.JsData) {
                if (xKey.toLowerCase() === xName) {
                    return decodeURIComponent(this.JsData[xKey]);
                }
            }
            return aDefault;
        }
        AsBool(aName, aDefault = false) {
            const xResult = this.AsString(aName);
            if (!xResult)
                return aDefault;
            return xResult.trim().toLowerCase() === 'true';
        }
        AsInt(aName, aDefault = null) {
            const xResult = this.AsString(aName);
            if (!xResult)
                return aDefault;
            return parseInt(xResult, 10);
        }
    }
    IntraWeb.Params = Params;
    let Browser;
    (function (Browser) {
        Browser[Browser["Chrome"] = 0] = "Chrome";
        Browser[Browser["Firefox"] = 1] = "Firefox";
        Browser[Browser["Safari"] = 2] = "Safari";
        Browser[Browser["Unsupported"] = 3] = "Unsupported";
    })(Browser || (Browser = {}));
    class Boot {
        static Browser = Browser.Unsupported;
        static BrowserVersion = 0;
        static BrowserIsMobile = false;
        static Integrity = '{%Integrity%}';
        static MegaLoad = false;
        static LoaderURL = window.location.origin + window.location.pathname;
        static ProjectSubPath = '';
        static BootScript = null;
        static InitialIwmlURL;
        static Target;
        static WordPress = false;
        static WordPressBody = null;
        static Params = new Params();
        static ParamSource = null;
        static ParamTestFlag = null;
        static Entry() {
            this.BootScript = document.currentScript;
            this.Params.JsData = this.BootScript.dataset;
            let xURL = new window.URL(this.BootScript.src);
            this.Params.JsQuery = xURL.searchParams;
            Boot.Params.AllowDocParams = this.Params.AsBool('AllowDocParams', true);
            xURL = new window.URL(window.location.href);
            this.Params.UrlQuery = xURL.searchParams;
            this.ParamTestFlag = this.Params.AsString('TestFlag');
            Loader.LibPath = this.Params.AsString('LibPath');
            if (!Loader.LibPath)
                Loader.LibPath = this.GetPath(this.BootScript.src);
            this.ParamSource = this.Params.AsString('Source', '*');
            IntraWeb.DesignerIsActive = this.Params.AsBool('DesignerIsActive');
        }
        static IWPrefix = 'IntraWeb_';
        static FindTarget() {
            const xTarget = Boot.Params.AsString('Target', '*');
            if (xTarget === '*') {
                Boot.Target = document.querySelector('.IntraWeb:not([data-class])');
                if (Boot.Target)
                    return;
                if (Boot.WordPress) {
                    Boot.Target = document.querySelector('.entry-content');
                    if (Boot.Target) {
                        Boot.WordPressBody = Boot.Target.innerHTML;
                        return;
                    }
                }
                Boot.Target = document.body;
                return;
            }
            Boot.Target = document.querySelector(xTarget);
            if (!Boot.Target)
                throw Error('Target not found in DOM: ' + Boot.Target);
        }
        static Message(aHTML) {
            Boot.Target.innerHTML = aHTML;
        }
        static GetPath(aURL) {
            if (aURL.endsWith('/'))
                return aURL;
            const i = aURL.lastIndexOf('/');
            if (i === -1)
                throw Error('Unable to locate path in URL: ' + aURL);
            return aURL.slice(0, i + 1);
        }
        static CheckBrowser() {
            const xUA = navigator.userAgent;
            const Check = (aMinVer, aBrowser, aVerPos, aExpr) => {
                if (aExpr) {
                    Boot.Browser = aBrowser;
                    const IsMobile = () => {
                        const xNavigator = navigator;
                        if (xNavigator.userAgentData?.mobile !== undefined)
                            return xNavigator.userAgentData.mobile;
                        return window.matchMedia('(pointer: coarse)').matches && window.matchMedia('(max-width: 900px)').matches;
                    };
                    Boot.BrowserIsMobile = IsMobile();
                    const xParts = aExpr[aVerPos].split('.');
                    if (xParts.length === 1) {
                        this.BrowserVersion = Number(xParts[0]);
                    }
                    else {
                        this.BrowserVersion = Number(xParts[0] + '.' + xParts[1]);
                    }
                    if (this.BrowserVersion < aMinVer) {
                        window.alert('Your browser version (' + Browser[aBrowser] + ' ' + this.BrowserVersion + ') is out of date. Please update your browser.');
                    }
                    return true;
                }
                return false;
            };
            if (xUA.indexOf('MSIE') >= 0 || xUA.indexOf('Trident') >= 0 || xUA.indexOf('Edge') >= 0) {
                window.alert('Internet Explorer is not supported. Even Microsoft ghosted it. Try something that still has a pulse.');
                return false;
            }
            else if (Check(63, Browser.Chrome, 1, xUA.match(/Chrome\/([\d.]+)/) || xUA.match(/CriOS\/([\d.]+)/))) {
            }
            else if (Check(63, Browser.Firefox, 1, xUA.match(/Firefox\/([\d.]+)/))) {
            }
            else if (Check(11, Browser.Safari, 2, xUA.match(/(Version)\/([0-9\.]+).*Safari\/([0-9\.]+)/))) {
            }
            else {
                return window.confirm('Your browser is unrecognized. It might work, it might break the universe. Press OK to gamble, or cancel to be boring.');
            }
            return true;
        }
        static Error(aError) {
            let xMsg = aError.message.replace(/\r/g, '<br>');
            xMsg = xMsg.replace(/\n/g, '');
            Boot.Message('Error during load:<br>' + xMsg + '<br>(system achieved <i>peak</i> disappointment)');
        }
        static async MainAsync() {
            if (!document.body) {
                document.addEventListener('DOMContentLoaded', () => {
                    document.body.innerHTML = '<P>Some developer ignored the rules, broke the loader. IntraWeb is now running in protest mode.</P>'
                        + '<P>Hint: They tried to load me statically instead of using DOMContentLoaded.</P>';
                });
                return;
            }
            const xRoot = window ? window : global;
            Boot.MegaLoad = xRoot.Atozed !== undefined;
            Boot.CheckBrowser();
            if (Boot.MegaLoad) {
                try {
                    Boot.Entry();
                }
                catch (ex) {
                    document.body.innerHTML =
                        '<h1>Unlucky Numbers: 404</h1>'
                            + '<p>' + ex.message + '</p>'
                            + "<p>Don't give up. IntraWeb sees success in your near future.</p>";
                }
            }
            else {
                Boot.Entry();
            }
            try {
                Boot.WordPress = (typeof window.wp !== 'undefined');
                this.FindTarget();
                if (!this.MegaLoad) {
                    await Loader.LoadScriptsAsync(Loader.LibPath, ['Local.js']);
                    await Loader.LoadScriptsAsync(Loader.LibPath, IntraWeb.Local.Scripts.DevLibs);
                }
                IntraWeb.System.Run();
                await Loader.LoadScriptsAsync(IntraWeb.URL.ExpansionPaths.ProjectRoot, ['App.gen.js'], false);
                for (const xName in IntraWeb.App.UserPages) {
                    const xProp = IntraWeb.App.UserPages[xName];
                    if (xProp instanceof IntraWeb.PageLoader) {
                        await xProp.LoadCode();
                    }
                }
                await IntraWeb.Page.LoadCode(Boot.InitialIwmlURL);
                const xPage = IntraWeb.Page.CreateFromURL(Boot.InitialIwmlURL);
                IntraWeb.App.PageMgr.Show(xPage);
                IntraWeb.IWS.Init(Boot.InitialIwmlURL);
                Boot.Target.style.removeProperty('display');
            }
            catch (aError) {
                Boot.Error(aError);
            }
        }
    }
    IntraWeb.Boot = Boot;
    Boot.MainAsync();
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=IntraWeb.js.map