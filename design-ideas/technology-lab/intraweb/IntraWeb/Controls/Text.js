"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class PreText extends IntraWeb.Control {
            Text = new IntraWeb.Props.Text(this);
            WhenClicked = new IntraWeb.DomEvent(this, 'click');
            CreateRoot() { return IntraWeb.New.Pre(); }
            GetParams() { return [this.Text]; }
            Render() {
                super.Render();
                if (this.DomChanged(this.Text))
                    this.Root.innerHTML = this.Text.Output();
            }
            DesignInit() {
                super.DesignInit();
                this.Text.Value = 'Text';
            }
        }
        Controls.PreText = PreText;
        class TextBase extends IntraWeb.Control {
            Color = new IntraWeb.Props.Color(this);
            Text = new IntraWeb.Props.Text(this);
            Hint = new Atozed.Props.String(this);
            WhenClicked = new IntraWeb.DomEvent(this, 'click');
            GetParams() { return [this.Text]; }
            static DesignGetIcon() { return '𝕋 '; }
            DesignInit() {
                super.DesignInit();
                this.Text.Value = 'Text';
            }
            Render() {
                super.Render();
                if (this.DomChanged(this.Text))
                    this.Root.innerHTML = this.Text.Output();
                this.Root.style.color = this.Color.Output();
                this.SetHint(this.Root, this.Hint.AsString);
            }
        }
        Controls.TextBase = TextBase;
        class Text extends TextBase {
            CreateRoot() { return IntraWeb.New.Span(); }
        }
        Controls.Text = Text;
        class TextDiv extends TextBase {
            CreateRoot() { return IntraWeb.New.Div(); }
        }
        Controls.TextDiv = TextDiv;
        class DiffViewer extends IntraWeb.Control {
            Lines = new Atozed.Props.StringArray(this);
            _Pre = null;
            CreateRoot() { return this._Pre = IntraWeb.New.Pre(); }
            Render() {
                super.Render();
                const xPre = this._Pre;
                if (this.DomChanged(this.Lines)) {
                    let xHTML = '';
                    for (let x of this.Lines.Value) {
                        if (x.startsWith('+') || x.startsWith('-')) {
                            const xChar1 = x[0];
                            x = x.substring(1);
                            const xIndent = ' '.repeat(x.length - x.trimStart().length);
                            x = x.trimStart();
                            if (xChar1 === '+') {
                                xHTML += xIndent + '<span style="color: #0000FF;"><strong>' + x + '</strong></span>\n';
                            }
                            else if (xChar1 === '-') {
                                xHTML += xIndent + '<span style="color: #FF0000;"><strike> + ' + x + '</strike></span>\n';
                            }
                        }
                        else {
                            xHTML += x + '\r\n';
                        }
                    }
                    xPre.innerHTML = xHTML;
                }
            }
        }
        Controls.DiffViewer = DiffViewer;
        class Header extends Controls.DivControl {
            _DomHeading = null;
            Level = new Atozed.Props.Int(this, 3);
            Text = new IntraWeb.Props.Text(this);
            GetParams() { return [this.Level, this.Text]; }
            Render() {
                super.Render();
                if (this.DomChanged(this.Level)) {
                    this.Root.replaceChildren();
                    this._DomHeading = IntraWeb.New.Heading(this.Root, this.Level.Value);
                }
                if (this.DomChanged(this.Text))
                    this._DomHeading.innerHTML = this.Text.Output();
            }
        }
        Controls.Header = Header;
        class EOL extends IntraWeb.Control {
            CreateRoot() { return IntraWeb.New.BR(); }
        }
        Controls.EOL = EOL;
        class Space extends Controls.SpanControl {
            CreateRoot() {
                const xResult = super.CreateRoot();
                xResult.innerHTML = '&nbsp;';
                return xResult;
            }
        }
        Controls.Space = Space;
        class StatusIndicator extends Controls.SpanControl {
            Indicators = new Atozed.Props.StringArray(this, ['', '&#10060;', '&#9989;']);
            Value = new Atozed.Props.Int(this);
            GetParams() { return [this.Value]; }
            Render() {
                super.Render();
                this.Root.innerHTML = this.Indicators.Value[this.Value.Value];
            }
        }
        Controls.StatusIndicator = StatusIndicator;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Text.js.map