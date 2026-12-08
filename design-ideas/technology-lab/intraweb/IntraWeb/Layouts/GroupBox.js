"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class GroupBox extends IntraWeb.LayoutBase {
            Caption = new IntraWeb.Props.Text(this);
            GetParams() { return [this.Caption]; }
            _Fieldset = null;
            _Legend = null;
            CreateRoot() {
                this._Fieldset = IntraWeb.New.Fieldset();
                this._Legend = IntraWeb.New.Legend();
                this._Fieldset.appendChild(this._Legend);
                return this._Fieldset;
            }
            InitCellListDOM() {
                this._ContainerDOM = IntraWeb.New.Div();
                this._Fieldset.appendChild(this.ContainerDOM);
                super.InitCellListDOM();
            }
            Render() {
                super.Render();
                if (this.DomChanged(this.Caption)) {
                    this._Legend.innerHTML = this.Caption.Output();
                    this._Legend.style.display = this.Caption.HasText ? 'initial' : 'none';
                }
            }
        }
        Controls.GroupBox = GroupBox;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=GroupBox.js.map