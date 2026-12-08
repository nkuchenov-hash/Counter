"use strict";
var IntraWeb;
(function (IntraWeb) {
    class LUID {
        static Get() {
            return new Date().getTime().toString(36) + Math.random().toString(36).slice(2);
        }
    }
    IntraWeb.LUID = LUID;
    class URL {
        static ExpansionPaths = {};
        static JsURL;
        static Init() {
            if (window !== undefined) {
                URL.JsURL = window.URL;
                this.ExpansionPaths.IWLib = IntraWeb.Loader.LibPath;
                this.ExpansionPaths.IWDoc = this.GetPath(window.location.origin + window.location.pathname);
                this.ExpansionPaths.IWRoot = IntraWeb.Boot.Params.AsString('AppPath', this.ExpansionPaths.IWDoc);
            }
        }
        static EnsureDefaultDoc(aURL, aExt) {
            if (!aURL)
                return '';
            if (!aExt.startsWith('.'))
                aExt = '.' + aExt;
            const xParts = new window.URL(URL.Expand(aURL));
            let xURL = xParts.origin + xParts.pathname;
            if (xURL.endsWith('/'))
                xURL += 'Index' + aExt;
            return xURL + xParts.search;
        }
        static _CacheBuster = '?' + LUID.Get();
        static Get(aURL, aThrowOnError = true, aWithCredentials = false, aCacheBuster = false) {
            aURL = this.Expand(aURL);
            if (aURL.toLocaleLowerCase().endsWith('.iwml'))
                aCacheBuster = true;
            if (aCacheBuster)
                aURL += URL._CacheBuster;
            return Atozed.HTTP.Get(aURL, aThrowOnError, aWithCredentials);
        }
        static Expand(aBasePath, aSubPath = null) {
            let xURL = null;
            if (aSubPath && (aSubPath.startsWith('~'))) {
                xURL = aSubPath;
            }
            else if (aBasePath && (aBasePath.startsWith('~'))) {
                xURL = aBasePath;
            }
            else {
                if (!aSubPath) {
                    aSubPath = aBasePath;
                    aBasePath = this.GetPath(window.location.origin + window.location.pathname);
                }
                const xParts = aSubPath.split(':');
                if (xParts.length > 1) {
                    if (!xParts[0].includes('/') && xParts[1].startsWith('//')) {
                        xURL = aSubPath;
                    }
                }
                if (!xURL) {
                    if (!aBasePath.endsWith('/'))
                        throw Error('Unable to merge URLs.');
                    xURL = this.Merge(aBasePath, aSubPath);
                }
            }
            if (xURL.startsWith('~')) {
                const xParts = Atozed.Stringer.TwoSplit(xURL, '/');
                let xTag = xParts[0].slice(1);
                if (xParts.length !== 2)
                    throw Error('Invalid path expander found: ' + xURL);
                if (!xTag)
                    xTag = 'IWRoot';
                xURL = this.Merge(URL.ExpansionPaths[xTag], xParts[1]);
            }
            return xURL;
        }
        static Merge(aBaseURL, aSubURL) {
            const xURL = new this.JsURL(aSubURL, aBaseURL);
            return xURL.href;
        }
        static CacheBuster = (new Date()).getTime().toString();
        static CacheBust(aURL) {
            return aURL + '?' + URL.CacheBuster;
        }
        static ChangeExt(aURL, aExt) {
            const iSlash = aURL.lastIndexOf('/');
            const iDot = aURL.lastIndexOf('.');
            if (iSlash < iDot)
                aURL = aURL.slice(0, iDot);
            return aURL + aExt;
        }
        static GetPath(aURL) {
            if (!aURL)
                return '';
            aURL = URL.RemoveParams(aURL);
            if (aURL.endsWith('/'))
                return aURL;
            const i = aURL.lastIndexOf('/');
            if (i === -1)
                throw Error('Unable to locate path in URL.');
            return aURL.slice(0, i + 1);
        }
        static RemoveParams(aURL) {
            const xURL = new this.JsURL(aURL);
            return xURL.origin + xURL.pathname;
        }
        static IsHTML(aURL) {
            const xPath = this.RemoveParams(aURL).toLowerCase();
            return xPath.endsWith('.html') || xPath.endsWith('.htm');
        }
        static IsIWML(aURL) {
            const xPath = this.RemoveParams(aURL).toLowerCase();
            return xPath.endsWith('.iwml');
        }
    }
    IntraWeb.URL = URL;
    class Config {
        _Locale = '';
        get Locale() { return this._Locale; }
        set Locale(aValue) {
            Config.CheckLocale(aValue);
            this._Locale = aValue;
        }
        static CheckLocale(aValue) {
            if (!aValue) {
                return;
            }
            else if (aValue.length === 2) {
                return;
            }
            else if (aValue.length === 5 && aValue.charAt(3) === '-') {
                return;
            }
            throw Error('Invalid locale: ' + aValue);
        }
    }
    IntraWeb.Config = Config;
    class System {
        static Config = new Config();
        static Init() {
            IntraWeb.Control.InitNamespace('', false);
            const xJS = IntraWeb.Loader.JsURLs;
            const xJQueryIsLoaded = () => window['jQuery'];
            xJS.JQuery = () => {
                if (xJQueryIsLoaded()) {
                    xJS.JQuery = null;
                    return null;
                }
                const xCloudflare = 'https://cdnjs.cloudflare.com/ajax/libs/';
                return xCloudflare + 'jquery/3.7.1/jquery.min.js';
            };
            URL.Init();
            IntraWeb.Bindings.Init();
        }
        static Run() {
            this.Init();
            let xIwmlURL = IntraWeb.Boot.ParamSource;
            let xFirst = location.search ? location.search.slice(1).split('&')[0] : '';
            if (xFirst.includes('='))
                xFirst = '';
            if (xFirst)
                xIwmlURL = xFirst;
            if (xIwmlURL === '*') {
                xIwmlURL = window.location.origin + window.location.pathname;
                if (!xIwmlURL.endsWith('/')) {
                    xIwmlURL = URL.ChangeExt(xIwmlURL, '.iwml');
                }
            }
            else if (!xIwmlURL.endsWith('/') && !xIwmlURL.toLowerCase().endsWith('.iwml')) {
                xIwmlURL += '.iwml';
            }
            if (xIwmlURL.startsWith('$')) {
                xIwmlURL = xIwmlURL.substring(1);
                Atozed.HTTP.Get(xIwmlURL, false, true);
                Atozed.HTTP.Get(xIwmlURL + '$/StartCheck', false, true);
                Atozed.HTTP.Get(xIwmlURL, false, true);
                xIwmlURL = xIwmlURL + '$17IWML/Full.iwml';
            }
            else {
                const xURL = URL.Expand(URL.ExpansionPaths.IWDoc, xIwmlURL);
                URL.ExpansionPaths.ProjectRoot = URL.GetPath(xURL);
            }
            IntraWeb.Boot.ProjectSubPath = xIwmlURL.substring(0, xIwmlURL.lastIndexOf('/') + 1);
            xIwmlURL = URL.Expand(URL.ExpansionPaths.IWDoc, xIwmlURL);
            xIwmlURL = URL.EnsureDefaultDoc(xIwmlURL, 'iwml');
            IntraWeb.Boot.InitialIwmlURL = xIwmlURL;
        }
    }
    IntraWeb.System = System;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=System.js.map