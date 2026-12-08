"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class DataTable extends IntraWeb.Control {
            ArrowUp = new Atozed.Props.String(this, '↑');
            ArrowDown = new Atozed.Props.String(this, '↓');
            Data = new Atozed.Props.StringArray(this);
            WhenGetHeader = new IntraWeb.ControlEvent(this);
            DataArray;
            _Table;
            CreateRoot() { return this._Table = IntraWeb.New.Table(); }
            Clear() { this.DataArray = new Array(); }
            Render() {
                super.Render();
                if (this.Data.HasText && this.DomChanged(this.Data)) {
                    this.DataArray = JSON.parse(this.Data.AsString);
                }
                const xData = this.DataArray;
                if (xData.length) {
                    this._Table.replaceChildren();
                    const xColNames = Object.keys(xData[0]);
                    const xHead = IntraWeb.New.TableHead(this._Table);
                    for (let xColName of xColNames) {
                        const xColName2 = this.WhenGetHeader.Call(xColName);
                        if (xColName2)
                            xColName = xColName2;
                        const xCell = IntraWeb.New.TableHeadCell(xHead);
                        xCell.innerHTML = xColName;
                    }
                    const xTBody = IntraWeb.New.TableBody(this._Table);
                    const xHTML = new Array();
                    for (const xRow of xData) {
                        xHTML.push('<tr>');
                        for (const xCol of xColNames) {
                            const xVal = xRow[xCol];
                            let xText = '';
                            if (xVal !== null && xVal !== undefined)
                                xText = xVal.toString();
                            xHTML.push('<td>' + xText + '</td>');
                        }
                        xHTML.push('</tr>');
                    }
                    xHTML.push('</tbody>');
                    xTBody.innerHTML = xHTML.join('\n');
                }
            }
        }
        Controls.DataTable = DataTable;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=DataTable.js.map