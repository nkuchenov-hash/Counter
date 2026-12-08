"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Debugger {
        static Active = false;
        static Trigger = false;
        static RendererHeader(aVal) {
            let xResult = aVal.ClassName;
            if (aVal.Name.HasText)
                xResult += ':' + aVal.Name;
            if (aVal.PUID)
                xResult += '.' + aVal.PUID;
            return xResult;
        }
        Log(aVal) {
            if (!Debugger.Active)
                return;
            if (aVal instanceof IntraWeb.Renderer) {
                if (aVal instanceof IntraWeb.Control) {
                    const xLayout = aVal.Cell.Layout;
                    if (xLayout) {
                        console.log('Layout: ' + Debugger.RendererHeader(xLayout));
                        console.log('  .Children: ' + xLayout.Cells.Length);
                    }
                    console.log('    Cell: ' + Debugger.RendererHeader(aVal.Cell));
                    const xCellArray = xLayout.Cells._Array;
                    const xPos = xCellArray.indexOf(aVal.Cell);
                    console.log('      .Pos: ' + xPos);
                }
                console.log('      ' + Debugger.RendererHeader(aVal));
            }
            else {
                console.log(aVal);
            }
        }
    }
    IntraWeb.Debugger = Debugger;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Debugger.js.map