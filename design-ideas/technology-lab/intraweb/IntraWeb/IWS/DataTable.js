"use strict";
var IntraWeb;
(function (IntraWeb) {
    var IWS;
    (function (IWS) {
        class DataTable extends IWS.Handler {
            static {
                IWS.Register(DataTable);
            }
            Initialize(aPageURL, aReadSite) {
                const xSlots = document.querySelectorAll('.IntraWeb[data-class="DataTable"]');
                if (!xSlots.length)
                    return;
                const xSite = aReadSite();
                if (!xSite)
                    return;
                const xPath = decodeURIComponent(new window.URL(aPageURL).pathname.slice(xSite._Root.pathname.length));
                const xPage = xSite._Pages.find(aPage => aPage && typeof aPage === 'object' && 'Path' in aPage && aPage.Path === xPath);
                if (!xPage || typeof xPage !== 'object' || !('DataTable' in xPage) || !xPage.DataTable
                    || typeof xPage.DataTable !== 'object')
                    return;
                const xData = xPage.DataTable;
                if (!('Caption' in xData) || typeof xData.Caption !== 'string' || !xData.Caption.trim()
                    || !('Rows' in xData) || !Array.isArray(xData.Rows) || !xData.Rows.length)
                    return;
                const xColumns = xData.Rows[0];
                if (!Array.isArray(xColumns) || !xColumns.length)
                    return;
                const xRows = xData.Rows;
                if (xRows.some(aRow => !Array.isArray(aRow) || aRow.length !== xColumns.length
                    || aRow.some(aCell => typeof aCell !== 'string')))
                    return;
                for (const xSlot of xSlots) {
                    const xRegion = document.createElement('div');
                    xRegion.className = 'IwsDataTable';
                    xRegion.tabIndex = 0;
                    xRegion.setAttribute('role', 'region');
                    xRegion.setAttribute('aria-label', xData.Caption);
                    const xTable = document.createElement('table');
                    const xCaption = document.createElement('caption');
                    xCaption.textContent = xData.Caption;
                    xTable.appendChild(xCaption);
                    const xHead = document.createElement('thead');
                    const xBody = document.createElement('tbody');
                    xHead.appendChild(this.Row(xColumns, true, false));
                    for (const xRow of xRows.slice(1))
                        xBody.appendChild(this.Row(xRow, false, 'RowHeaders' in xData && xData.RowHeaders === true));
                    xTable.append(xHead, xBody);
                    xRegion.appendChild(xTable);
                    xSlot.replaceChildren(xRegion);
                }
            }
            Row(aValues, aColumnHeaders, aRowHeader) {
                const xRow = document.createElement('tr');
                for (const [xIndex, xValue] of aValues.entries()) {
                    const xHeader = aColumnHeaders || (aRowHeader && xIndex === 0);
                    const xCell = document.createElement(xHeader ? 'th' : 'td');
                    if (xHeader)
                        xCell.setAttribute('scope', aColumnHeaders ? 'col' : 'row');
                    xCell.textContent = xValue;
                    xRow.appendChild(xCell);
                }
                return xRow;
            }
        }
        IWS.DataTable = DataTable;
    })(IWS = IntraWeb.IWS || (IntraWeb.IWS = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=DataTable.js.map