"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        let FormLayoutEnum;
        (function (FormLayoutEnum) {
            FormLayoutEnum[FormLayoutEnum["Horizontal"] = 0] = "Horizontal";
            FormLayoutEnum[FormLayoutEnum["Vertical"] = 1] = "Vertical";
        })(FormLayoutEnum = Controls.FormLayoutEnum || (Controls.FormLayoutEnum = {}));
        class CellForm extends IntraWeb.CellContainer {
            Title = new IntraWeb.Props.Text(this);
            _RowDiv = null;
            _TitleDiv = null;
            CreateRoot() {
                const xForm = this.Parent;
                this._RowDiv = IntraWeb.New.Div();
                this._RowDiv.style.display = 'table-row';
                let xControlRow = this._RowDiv;
                let xResult;
                if (xForm.Layout.Value === FormLayoutEnum.Vertical) {
                    xControlRow = IntraWeb.New.Div();
                    xControlRow.style.display = 'table-row';
                    throw Error('Fix!');
                }
                else {
                    xResult = this._RowDiv;
                }
                this._TitleDiv = IntraWeb.New.Div(this._RowDiv);
                this._TitleDiv.style.display = 'table-cell';
                if (xForm.Layout.Value === FormLayoutEnum.Horizontal) {
                    this._TitleDiv.style.paddingRight = '5pt';
                    this._TitleDiv.style.textAlign = 'right';
                }
                const xCtrlDiv = IntraWeb.New.Div(xControlRow);
                xCtrlDiv.style.display = 'table-cell';
                xCtrlDiv.style.paddingBottom = '5pt';
                this._ControlContainer = xCtrlDiv;
                return xResult;
            }
            Render() {
                super.Render();
                const xForm = this.Parent;
                const xMdText = xForm.TitlePrefix + this.Title.Value + xForm.TitleSuffix;
                const xMD = new IntraWeb.Markdown(this);
                this._TitleDiv.innerHTML = xMD.Process(xMdText);
            }
        }
        Controls.CellForm = CellForm;
        class Form extends IntraWeb.LayoutBase {
            Layout = new Atozed.Props.Enum(this, FormLayoutEnum);
            TitlePrefix = new Atozed.Props.String(this);
            TitleSuffix = new Atozed.Props.String(this);
            _Table;
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Horizontal; }
            CreateRoot() {
                this._Table = IntraWeb.New.Div();
                this._Table.style.display = 'table';
                this._Table.style.borderCollapse = 'collapse';
                return this._Table;
            }
            CreateCell(aCtrl) { return new CellForm(aCtrl); }
        }
        Controls.Form = Form;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Form.js.map