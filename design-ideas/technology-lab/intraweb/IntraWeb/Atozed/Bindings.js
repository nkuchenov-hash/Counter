"use strict";
var Atozed;
(function (Atozed) {
    var Binding;
    (function (Binding_1) {
        class Field {
            Name;
            ParamText = null;
            ParseNamedParams() {
                const xResult = {};
                const xParams = Atozed.Stringer.Split(this.ParamText, ' ', '()').filter(x => x.trim());
                ;
                for (const xParam of xParams) {
                    const xPair = Atozed.Stringer.TwoSplit(xParam, ':');
                    const xName = xPair[0];
                    const xVal = Atozed.Stringer.RemoveBrackets(xPair[1], '()');
                    xResult[xName.toUpperCase()] = xVal ? xVal : '';
                }
                return xResult;
            }
            SplitArgs(aText) {
                const xResult = new Array();
                if (!aText)
                    return xResult;
                let xCurrent = '';
                let xQuote = '';
                let xEscaped = false;
                for (let i = 0; i < aText.length; i++) {
                    const xChar = aText[i];
                    if (xEscaped) {
                        xCurrent += xChar;
                        xEscaped = false;
                    }
                    else if (xChar === '\\') {
                        xCurrent += xChar;
                        xEscaped = true;
                    }
                    else if (xQuote !== '') {
                        xCurrent += xChar;
                        if (xChar === xQuote)
                            xQuote = '';
                    }
                    else if (xChar === "'" || xChar === '"') {
                        xCurrent += xChar;
                        xQuote = xChar;
                        continue;
                    }
                    else if (xChar === ',') {
                        xResult.push(xCurrent.trim());
                        xCurrent = '';
                    }
                    else {
                        xCurrent += xChar;
                    }
                }
                if (xQuote !== '')
                    throw new Error('Unterminated string literal.');
                xResult.push(xCurrent.trim());
                return xResult;
            }
            ParseArguments(aObj) {
                const xArgs = this.SplitArgs(this.ParamText);
                const xResult = new Array();
                for (const x of xArgs) {
                    if (x.startsWith('=')) {
                        const xBinding = Atozed.Binding.Expression.CreateBinding(aObj, x.slice(1));
                        const xValue = xBinding.GetValueAsString();
                        xResult.push(xValue);
                    }
                    else if ((x.startsWith("'") && x.endsWith("'")) || (x.startsWith('"') && x.endsWith('"'))) {
                        xResult.push(x.slice(1, -1));
                    }
                    else {
                        const xNum = Number(x);
                        if (Number.isFinite(xNum)) {
                            xResult.push(xNum);
                        }
                        else {
                            throw new Error('Invalid constant: ' + x);
                        }
                    }
                }
                return xResult;
            }
            constructor(aText) {
                const xParts = Atozed.Stringer.TwoSplit(aText, '(');
                this.Name = xParts[0];
                let xParams = xParts[1] ? xParts[1].trim() : '';
                if (xParams) {
                    if (!xParams.endsWith(')'))
                        throw Error('No ending ) found while parsing parameters.');
                    this.ParamText = xParams.slice(0, -1).trim();
                    ;
                }
            }
        }
        Binding_1.Field = Field;
        class Creator {
            Type;
            CreateFunc;
            constructor(aType, aCreateFunc) {
                this.Type = aType.toUpperCase();
                this.CreateFunc = aCreateFunc;
            }
        }
        Binding_1.Creator = Creator;
        class Expression {
            static DefaultType;
            Object;
            Expression;
            Type;
            Fields = new Array();
            Modifier = '';
            static Creators = new Array();
            static AddCreator(aType, aCreateFunc) {
                const xCreator = new Creator(aType, aCreateFunc);
                Expression.Creators.push(xCreator);
            }
            static CreateBinding(aObj, aExpression) {
                const xBindings = new Expression(aObj, aExpression);
                return xBindings.Create();
            }
            constructor(aObj, aExpr) {
                this.Object = aObj;
                aExpr = aExpr.trim();
                this.Expression = aExpr;
                const xParts = Atozed.Stringer.Split(aExpr, '.', '()');
                const xLast = xParts.pop();
                const xLastParts = Atozed.Stringer.Split(xLast, ':', '()');
                if (xLastParts[1])
                    this.Modifier = xLastParts[1];
                xParts.push(xLastParts[0]);
                this.Type = new Field(xParts.shift());
                for (const xField of xParts) {
                    this.Fields.push(new Field(xField));
                }
            }
            Create() {
                let xType = this.Type.Name.toUpperCase();
                if (!xType && Expression.DefaultType)
                    xType = Expression.DefaultType;
                let xBinding;
                for (const xCreator of Expression.Creators) {
                    if (xCreator.Type === xType) {
                        xBinding = xCreator.CreateFunc(this);
                        xBinding.ModifierString = this.Modifier;
                        break;
                    }
                }
                if (!xBinding)
                    throw Error('Cannot match binding for ' + xType);
                return xBinding;
            }
        }
        Binding_1.Expression = Expression;
        class Binding {
            get Value() { return this.GetValue(); }
            set Value(aValue) { this.SetValue(aValue); }
            SetValue(aValue) { throw Error('This binding does not support updating.'); }
            IsUsable() { return true; }
            ModifierString = null;
            GetValueAsString() {
                let xResult = this.GetValue();
                const xType = Atozed.TypeOf(xResult);
                if (xType.IsNumber) {
                    xResult = xResult.toString();
                }
                else if (xType.IsBoolean) {
                    xResult = xResult ? 'true' : 'false';
                }
                else if (xType.IsObject && xResult) {
                    xResult = xResult.toString();
                }
                if (xResult === null)
                    return '';
                return xResult;
            }
        }
        Binding_1.Binding = Binding;
        class ObjBase extends Binding {
            FieldName;
            _FieldNameParts;
            constructor(aFieldName) {
                super();
                this.FieldName = aFieldName.trim();
                this._FieldNameParts = this.FieldName.split('.');
            }
            IsUsable() {
                return this.FindTarget() !== undefined;
            }
            FindTarget(aFieldReducer) {
                let xData = this.GetTargetObj();
                if (!xData)
                    return undefined;
                let xFieldParts = this._FieldNameParts;
                if (aFieldReducer)
                    xFieldParts = this._FieldNameParts.slice(0, aFieldReducer);
                for (const xPart of xFieldParts) {
                    xData = xData[xPart];
                    if (xData === undefined || xData === null)
                        break;
                }
                return xData;
            }
            GetRawValue() {
                let xData = this.FindTarget();
                if (xData === undefined || xData === null) {
                    return '';
                }
                else if (xData instanceof Atozed.Props.Property) {
                    return xData.Value;
                }
                return xData;
            }
            GetValue() {
                let xData = this.GetRawValue();
                if (this.ModifierString) {
                    const xModifier = Binding_1.Modifiers.Modifiers.Get(this.ModifierString, xData);
                    if (xModifier)
                        xData = xModifier.Get(this.ModifierString, xData);
                }
                return xData;
            }
            SetValue(aValue) {
                let xData = this.FindTarget(-1);
                if (xData === undefined || xData === null)
                    return;
                const xPropName = this._FieldNameParts[this._FieldNameParts.length - 1];
                const xProp = xData[xPropName];
                if (xProp === undefined)
                    return;
                if (this.ModifierString) {
                    const xModifier = Binding_1.Modifiers.Modifiers.Get(this.ModifierString, aValue);
                    if (xModifier) {
                        aValue = xModifier.Set(this.ModifierString, aValue);
                        if (aValue === null)
                            return;
                    }
                }
                if (xProp instanceof Atozed.Props.Property) {
                    xProp.Value = aValue;
                }
                else {
                    xData[xPropName] = aValue;
                }
            }
        }
        Binding_1.ObjBase = ObjBase;
        class Obj extends ObjBase {
            _Object;
            GetTargetObj() { return this._Object; }
            constructor(aFieldName, aObj) {
                super(aFieldName);
                this._Object = aObj;
            }
        }
        Binding_1.Obj = Obj;
        class RowKey extends ObjBase {
            Dataset;
            _Key;
            constructor(aDataset, aKey, aFieldName) {
                super(aFieldName);
                this.Dataset = aDataset;
                this._Key = aKey;
            }
            GetTargetObj() {
                return this.Dataset.RowByKey(this._Key);
            }
        }
        Binding_1.RowKey = RowKey;
        class RowIndex extends ObjBase {
            Dataset;
            _Index;
            constructor(aDataset, aIndex, aFieldName) {
                super(aFieldName);
                this.Dataset = aDataset;
                this._Index = aIndex;
            }
            GetTargetObj() {
                return this.Dataset.RowByIndex(this._Index);
            }
        }
        Binding_1.RowIndex = RowIndex;
        class Cursor extends ObjBase {
            Cursor;
            GetTargetObj() {
                return this.Cursor.Data;
            }
            constructor(aCursor, aFieldName) {
                super(aFieldName);
                this.Cursor = aCursor;
            }
        }
        Binding_1.Cursor = Cursor;
        class Function extends Obj {
            _Args;
            constructor(aFieldName, aArgs, aCode) {
                super(aFieldName, aCode);
                this._Args = aArgs;
            }
            GetRawValue() {
                let xData = this.FindTarget();
                const xType = Atozed.TypeOf(xData);
                if (xType.IsFunction) {
                    const xFunc = xData;
                    xData = xFunc.call(this.GetTargetObj(), ...this._Args);
                }
                else {
                    throw Error('Function not found: ' + this._FieldNameParts);
                }
                if (this.ModifierString) {
                    const xModifier = Binding_1.Modifiers.Modifiers.Get(this.ModifierString, xData);
                    if (xModifier)
                        xData = xModifier.Get(this.ModifierString, xData);
                }
                return xData;
            }
        }
        Binding_1.Function = Function;
        class Rows extends Binding {
            _Dataset;
            _DefaultField;
            Join = '\r\n';
            Sort = '';
            Order = Atozed.Data.SortOrder.None;
            constructor(aDataset, aDefaultField) {
                super();
                this._Dataset = aDataset;
                this._DefaultField = aDefaultField;
            }
            GetValue() {
                let xResult;
                let xSortField = this.Sort;
                let xSortOrder = this.Order;
                if (xSortField) {
                    if (xSortOrder == Atozed.Data.SortOrder.None)
                        xSortOrder = Atozed.Data.SortOrder.Asc;
                }
                else {
                    if (xSortOrder !== Atozed.Data.SortOrder.None)
                        xSortField = this._DefaultField;
                }
                if (xSortField && xSortOrder !== Atozed.Data.SortOrder.None) {
                    xResult = this._Dataset.Trackers.map(q => q.Row);
                    if (this.Order === Atozed.Data.SortOrder.Asc) {
                        xResult.sort((a, b) => Atozed.ObjUtil.Compare(a[xSortField], b[xSortField]));
                    }
                    else if (this.Order === Atozed.Data.SortOrder.Desc) {
                        xResult.sort((a, b) => Atozed.ObjUtil.Compare(b[xSortField], a[xSortField]));
                    }
                    else {
                        throw Error('Unknown SortOrder specified: ' + Atozed.Data.SortOrder[xSortOrder]);
                    }
                    xResult = xResult.map((q) => q[this._DefaultField]);
                }
                else {
                    xResult = this._Dataset.Trackers.map(q => q.Row[this._DefaultField]);
                }
                return xResult.join(this.Join);
            }
        }
        Binding_1.Rows = Rows;
        class Static extends Binding {
            _Value;
            constructor(aValue) {
                super();
                this._Value = aValue;
            }
            GetValue() {
                return this._Value;
            }
            SetValue(aValue) {
                this._Value = aValue;
            }
        }
        Binding_1.Static = Static;
    })(Binding = Atozed.Binding || (Atozed.Binding = {}));
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Bindings.js.map