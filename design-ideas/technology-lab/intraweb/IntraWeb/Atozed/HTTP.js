"use strict";
var Atozed;
(function (Atozed) {
    class HTTP {
        ContentType = null;
        CacheBuster = false;
        ThrowOnError = true;
        WithCredentials = false;
        RequestNonCache = false;
        Request = new XMLHttpRequest();
        Execute(aVerb, aURL, aData = null) {
            let xReq = this.Request;
            xReq.open(aVerb.toUpperCase(), aURL, false);
            if (this.RequestNonCache) {
                xReq.setRequestHeader('Cache-Control', 'no-cache');
                xReq.setRequestHeader('Pragma', 'no-cache');
            }
            if (this.ContentType)
                xReq.setRequestHeader('Content-Type', this.ContentType);
            xReq.withCredentials = this.WithCredentials;
            if (this.ThrowOnError) {
                xReq.send(aData);
            }
            else {
                try {
                    xReq.send(aData);
                }
                catch (e) {
                    xReq = null;
                }
            }
            if (xReq && (xReq.status / 100 === 2)) {
                return xReq.responseText;
            }
            else if (this.ThrowOnError) {
                throw Error(aURL + '\n\n' + xReq.statusText + '\n\n' + xReq.responseText + '\n\n'
                    + 'Error Code ' + xReq.status + '\n' + aURL);
            }
            return null;
        }
        Patch(aURL, aData) { return this.Execute('PATCH', aURL, aData); }
        Post(aURL, aData) { return this.Execute('POST', aURL, aData); }
        Put(aURL, aData) { return this.Execute('PUT', aURL, aData); }
        Get(aURL) { return this.Execute('GET', aURL); }
        static Get(aURL, aThrowOnError = true, aWithCredentials = false) {
            const xHTTP = new HTTP();
            xHTTP.WithCredentials = aWithCredentials;
            xHTTP.ThrowOnError = aThrowOnError;
            return xHTTP.Get(aURL);
        }
        Delete(aURL) { return this.Execute('DELETE', aURL); }
        static Delete(aURL, aThrowOnError = true) {
            const xHTTP = new HTTP();
            xHTTP.ThrowOnError = aThrowOnError;
            return xHTTP.Delete(aURL);
        }
    }
    Atozed.HTTP = HTTP;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=HTTP.js.map