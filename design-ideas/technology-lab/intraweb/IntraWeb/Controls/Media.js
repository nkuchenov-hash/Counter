"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class Audio extends IntraWeb.Control {
            URL = new IntraWeb.Props.URL(this);
            Controls = new Atozed.Props.Boolean(this, true);
            Autoplay = new Atozed.Props.Boolean(this, false);
            Loop = new Atozed.Props.Boolean(this, false);
            Mute = new Atozed.Props.Boolean(this, false);
            _Audio;
            CreateRoot() { return this._Audio = IntraWeb.New.Audio(); }
            GetParams() { return [this.URL]; }
            Render() {
                super.Render();
                if (this.DomChanged(this.Controls))
                    this._Audio.controls = this.Controls.Value;
                if (this.DomChanged(this.Autoplay))
                    this._Audio.autoplay = this.Autoplay.Value;
                if (this.DomChanged(this.Loop))
                    this._Audio.loop = this.Loop.Value;
                if (this.DomChanged(this.Mute))
                    this._Audio.muted = this.Mute.Value;
                if (this.DomChanged(this.URL)) {
                    if (this.URL.HasText) {
                        this._Audio.src = IntraWeb.URL.Merge(this.Page.UrlPath, this.URL.Output());
                    }
                    else {
                        this._Audio.removeAttribute('src');
                        this._Audio.load();
                    }
                }
            }
        }
        Controls.Audio = Audio;
        class Image extends IntraWeb.Control {
            URL = new IntraWeb.Props.URL(this);
            _Image;
            CreateRoot() { return this._Image = IntraWeb.New.Image(); }
            GetParams() { return [this.URL]; }
            Render() {
                super.Render();
                if (this.DomChanged(this.URL)) {
                    this._Image.src = IntraWeb.URL.Merge(this.Page.UrlPath, this.URL.Output());
                }
            }
        }
        Controls.Image = Image;
        class YouTube extends IntraWeb.Control {
            VideoID = new Atozed.Props.String(this, '');
            PlaysInline = new Atozed.Props.Boolean(this, true);
            Autoplay = new Atozed.Props.Boolean(this, false);
            Mute = new Atozed.Props.Boolean(this, false);
            Controls = new Atozed.Props.Boolean(this, true);
            _IFrame;
            GetParams() { return [this.VideoID]; }
            CreateRoot() {
                this._IFrame = IntraWeb.New.IFrame();
                this._IFrame.style.border = 'none';
                this._IFrame.allow = 'encrypted-media';
                this._IFrame.allowFullscreen = true;
                return this._IFrame;
            }
            Render() {
                super.Render();
                const xParams = new Array();
                if (this.PlaysInline.Value)
                    xParams.push('playsinline=1');
                if (this.Autoplay.Value)
                    xParams.push('autoplay=1');
                if (this.Mute.Value)
                    xParams.push('mute=1');
                if (!this.Controls.Value)
                    xParams.push('controls=0');
                this._IFrame.src = 'https://www.youtube.com/embed/' + this.VideoID.Value
                    + (xParams.length ? '?' + xParams.join('&') : '');
            }
        }
        Controls.YouTube = YouTube;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Media.js.map