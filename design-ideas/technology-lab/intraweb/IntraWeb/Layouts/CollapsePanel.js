"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CollapsePanel extends IntraWeb.LayoutBase {
            Header = new IntraWeb.Props.HTML(this);
            HeaderColor = new IntraWeb.Props.Color(this, '#0077cc');
            HeaderTextColor = new IntraWeb.Props.Color(this, 'white');
            Open = new Atozed.Props.Boolean(this, true);
            GetParams() { return [this.Header]; }
            _Details;
            _Summary;
            CreateRoot() {
                this._Details = IntraWeb.New.Details();
                this._Summary = IntraWeb.New.Summary();
                const s = this._Summary.style;
                s.cursor = 'pointer';
                s.padding = '8px 12px';
                s.borderRadius = '6px';
                s.fontWeight = '600';
                s.backgroundColor = this.HeaderColor.Output();
                s.color = this.HeaderTextColor.Output();
                this._Details.appendChild(this._Summary);
                return this._Details;
            }
            UpdateFromDOM() {
                super.UpdateFromDOM();
                this.Open.Value = this._Details.open;
            }
            InitCellListDOM() {
                this._ContainerDOM = IntraWeb.New.Div();
                this._Details.appendChild(this.ContainerDOM);
                super.InitCellListDOM();
            }
            Render() {
                super.Render();
                this._Details.open = this.Open.Value;
                this._Details.style.width = 'fit-content';
                this._Summary.innerHTML = this.Header.AsString;
            }
        }
        Controls.CollapsePanel = CollapsePanel;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=CollapsePanel.js.map