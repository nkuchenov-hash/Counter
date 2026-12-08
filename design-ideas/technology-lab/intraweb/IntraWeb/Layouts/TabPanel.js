"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellTabPanel extends IntraWeb.CellDiv {
            Title = new Atozed.Props.String(this);
        }
        Controls.CellTabPanel = CellTabPanel;
        class TabPanel extends IntraWeb.LayoutBase {
            CssClassName = new Atozed.Props.String(this);
            SelectedIndex = new Atozed.Props.Int(this, 0, 0);
            SelectedColor = new IntraWeb.Props.Color(this, '#0077cc');
            SelectedTextColor = new IntraWeb.Props.Color(this, 'white');
            _SelectedControl = null;
            get SelectedControl() {
                if (!this.Cells.Length)
                    return null;
                if (this.SelectedIndex.Value >= this.Cells.Length)
                    return null;
                return this.Cells.Get(this.SelectedIndex.Value).Control;
            }
            set SelectedControl(aCtrl) {
                const xIdx = this.Cells.ToIndex(aCtrl);
                if (xIdx === -1)
                    throw Error('Invalid control specified TabPanel.SelectControl.');
                this.SelectedIndex.Value = xIdx;
            }
            _Buttons;
            CreateCell(aCtrl) { return new CellTabPanel(aCtrl); }
            CreateRoot() {
                const xRoot = IntraWeb.New.Div();
                this._Buttons = IntraWeb.New.Div();
                this._Buttons.style.borderBottom = '1px solid #999';
                xRoot.appendChild(this._Buttons);
                return xRoot;
            }
            InitCellListDOM() {
                this._ContainerDOM = IntraWeb.New.Div();
                this.Root.appendChild(this._ContainerDOM);
                super.InitCellListDOM();
            }
            Render() {
                super.Render();
                this._Buttons.replaceChildren();
                for (let i = 0; i < this.Cells.Length; i++) {
                    const xCell = this.Cells.Get(i);
                    xCell.Collapse();
                    const xTitle = xCell.Title.HasText ? xCell.Title.Value : (i + 1).toString();
                    const xButton = IntraWeb.New.Button(this._Buttons, xTitle);
                    xButton.style.display = 'inline-block';
                    xButton.style.cursor = 'pointer';
                    xButton.style.userSelect = 'none';
                    if (this.CssClassName.HasText) {
                        xButton.className = this.CssClassName.Value;
                    }
                    else {
                        xButton.style.all = 'unset';
                        xButton.style.font = 'inherit';
                        xButton.style.color = 'inherit';
                        xButton.style.background = 'inherit';
                        xButton.style.padding = '0px 8px';
                        xButton.style.border = '1px solid #ccc';
                        xButton.style.borderBottom = 'none';
                        xButton.style.borderTopLeftRadius = '6px';
                        xButton.style.borderTopRightRadius = '6px';
                        xButton.style.marginRight = '2px';
                    }
                    xButton.onclick = () => { this.SelectedIndex.Value = i; };
                    if (this.SelectedIndex.Value === i) {
                        if (this.CssClassName.HasText) {
                            xButton.className = this.CssClassName.Value + ' Selected';
                        }
                        else {
                            xButton.style.backgroundColor = this.SelectedColor.Output();
                            xButton.style.color = this.SelectedTextColor.Output();
                        }
                        xCell.Show();
                    }
                }
            }
        }
        Controls.TabPanel = TabPanel;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=TabPanel.js.map