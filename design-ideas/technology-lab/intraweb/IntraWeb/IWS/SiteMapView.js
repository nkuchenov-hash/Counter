"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class SiteMapView extends IWS.Menu {
            _Name = 'SiteMap';
            _Label = 'Site map';
            static {
                IWS.Register(SiteMapView);
            }
            IsVisible(aPage) {
                return !('SiteMap' in aPage && aPage.SiteMap === false);
            }
            ReadTitle(aPage, aDefault) {
                return aDefault;
            }
        }
        IWS.SiteMapView = SiteMapView;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=SiteMapView.js.map