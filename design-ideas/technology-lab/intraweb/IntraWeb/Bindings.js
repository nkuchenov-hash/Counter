"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Bindings {
        static Init() {
            const Expression = Atozed.Binding.Expression;
            Expression.DefaultType = 'DATA';
            Expression.AddCreator('DATA', (a) => {
                const xData = a.Fields.shift();
                const xFieldName = a.Fields.map(x => x.Name).join('.');
                const xPage = a.Object.Page;
                const xDS = xPage.GetDatasetByName(xData.Name);
                if (xData.ParamText) {
                    const xParts = xData.ParamText.split(':');
                    const xName = xParts[0].toUpperCase();
                    const xVal = xParts[1];
                    if (xName === 'KEY') {
                        return new Atozed.Binding.RowKey(xDS, xVal, xFieldName);
                    }
                    else if (xName === 'INDEX') {
                        return new Atozed.Binding.RowIndex(xDS, Number(xVal), xFieldName);
                    }
                    throw Error('Unknown locator specifier: ' + xName);
                }
                return new Atozed.Binding.Cursor(xDS.Cursor, xFieldName);
            });
            Expression.AddCreator('ROWS', (a) => {
                const xPage = a.Object.Page;
                const xDS = xPage.GetDatasetByName(a.Fields[0].Name);
                const xField = a.Fields[1].Name;
                const xBinding = new Atozed.Binding.Rows(xDS, xField);
                const xParams = a.Type.ParseNamedParams();
                if (xParams.JOIN)
                    xBinding.Join = xParams.JOIN;
                if (xParams.SORT)
                    xBinding.Sort = xParams.SORT;
                if (xParams.ORDER) {
                    xBinding.Order = Atozed.ObjUtil.EnumFromString(Atozed.Data.SortOrder, xParams.ORDER);
                }
                return xBinding;
            });
            Expression.AddCreator('*', (a) => {
                if (a.Object instanceof IntraWeb.Renderer == false)
                    throw Error('* binding only valid on Renderer subclasses.');
                const xFieldName = a.Fields.map(x => x.Name).join('.');
                return new BindingDefaultObj(a.Object, xFieldName);
            });
            Expression.AddCreator("''", (a) => {
                return new Atozed.Binding.Static(a.Type.ParamText);
            });
            Expression.AddCreator('URL', (a) => {
                return new Atozed.Binding.Static(IntraWeb.Boot.Params.AsString(a.Fields[0].Name, '', ''));
            });
            Expression.AddCreator('PAGE', (a) => {
                const xFieldName = a.Fields.map(x => x.Name).join('.');
                const xPage = a.Object.Page;
                return new Atozed.Binding.Obj(xFieldName, xPage.ControlsByName);
            });
            Expression.AddCreator('HTTP', (a) => {
                const xPage = a.Object.Page;
                const xHttpData = xPage.GetURL(a.Type.ParamText);
                return new Atozed.Binding.Static(xHttpData);
            });
            Expression.AddCreator('THIS', (a) => {
                const xFieldNames = a.Fields.map(x => x.Name).join('.');
                return new Atozed.Binding.Obj(xFieldNames, a.Object.Page.Code);
            });
            Expression.AddCreator('FN', (a) => {
                return new Atozed.Binding.Function(a.Fields[0].Name, a.Fields[0].ParseArguments(a.Object), a.Object.Page.Code);
            });
            Atozed.Binding.Expression.AddCreator('PROP', (a) => {
                const xPage = a.Object.Page;
                if (xPage.Properties[a.Fields[0].Name] === undefined) {
                    return new Atozed.Binding.Static('');
                }
                return new Atozed.Binding.Obj(a.Fields[0].Name, xPage.Properties);
            });
        }
    }
    IntraWeb.Bindings = Bindings;
    class BindingDefaultObj extends Atozed.Binding.ObjBase {
        _Parent;
        constructor(aParent, aFieldName) {
            super(aFieldName);
            this._Parent = aParent;
        }
        GetTargetObj() {
            let xBindingObj;
            let xRenderer = this._Parent;
            while (true) {
                xBindingObj = xRenderer.DefaultBindingObj;
                if (xBindingObj)
                    break;
                xRenderer = xRenderer.Parent;
                if (!xRenderer)
                    throw Error('Cannot find a DefaultBindingObj.');
            }
            return xBindingObj;
        }
    }
    IntraWeb.BindingDefaultObj = BindingDefaultObj;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Bindings.js.map