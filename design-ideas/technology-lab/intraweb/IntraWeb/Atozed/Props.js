"use strict";
var Atozed;
(function (Atozed) {
    var Props;
    (function (Props) {
        class Event {
            _Obj;
            constructor(aObj) { this._Obj = aObj; }
            _AttachedFuncs = new Map;
            Attach(aFunc, aID = '') {
                if (!aID)
                    aID = IntraWeb.LUID.Get();
                this._AttachedFuncs.set(aID, aFunc);
                return aID;
            }
            RemoveAttachment(aID) {
                this._AttachedFuncs.delete(aID);
            }
            ClearAttachments() {
                this._AttachedFuncs.clear();
            }
            Call(...aArgs) {
                if (this._AttachedFuncs.size) {
                    const xArgs = [this._Obj].concat(aArgs);
                    for (const xFunc of this._AttachedFuncs.values()) {
                        const xResult = xFunc.call(undefined, ...xArgs);
                        if (xResult !== undefined)
                            return xResult;
                    }
                }
                return undefined;
            }
        }
        Props.Event = Event;
        class Params extends Array {
        }
        Props.Params = Params;
        class Property {
            _Name;
            get Name() {
                if (!this._Name)
                    this.Object.InitPropNames();
                return this._Name;
            }
            Object = null;
            _BindingExpression = '';
            get BindingExpression() { return this._BindingExpression; }
            set BindingExpression(aValue) {
                this._BindingExpression = aValue;
                if (this._Binding !== undefined)
                    this._Binding = null;
            }
            SetStreamValue(aValue) {
                if (aValue.startsWith('==')) {
                    this.AsString = aValue.slice(1);
                }
                else if (aValue.startsWith('=')) {
                    this.BindingExpression = aValue.slice(1);
                }
                else {
                    this.AsString = aValue;
                }
            }
            _Binding = null;
            get Binding() {
                if (this._Binding === undefined)
                    return null;
                if (!this._Binding && this.BindingExpression) {
                    this._Binding = Atozed.Binding.Expression.CreateBinding(this.Object, this.BindingExpression);
                }
                return this._Binding;
            }
            set Binding(aValue) {
                this._BindingExpression = '';
                this._Binding = aValue;
            }
            _Locked = false;
            get Locked() { return this._Locked; }
            Lock() { this._Locked = true; }
            Unlock() { this._Locked = false; }
            WhenChanged = new Event(this);
            ValueChanged(aServer = true) {
                this.WhenChanged.Call();
                this.Object.PropertyChanged(this, aServer);
            }
            DoUpdateFromData() {
                if (this.Binding)
                    this.UpdateFromData();
            }
            DoUpdateToData() {
                if (this.Binding)
                    this.UpdateToData();
            }
            IsDifferent(aValue) { return this.Value !== aValue; }
            get AsString() { return this.toString(); }
            set AsString(aValue) { this.SetValueFromString(aValue); }
            _Value = null;
            WhenGetValue = new Event(this);
            GetValue() { return this._Value; }
            get Value() {
                const xResult = this.WhenGetValue.Call();
                if (xResult !== undefined)
                    return xResult;
                return this.GetValue();
            }
            WhenSetValue = new Event(this);
            SetInternalValue(aValue) { this._Value = aValue; }
            set Value(aValue) {
                this.SetValue(aValue);
            }
            SetValue(aValue, aUpdateBinding = true) {
                if (this._Locked)
                    throw Error('Property ' + this.Name + ' is readonly.');
                if (this.IsDifferent(aValue)) {
                    aValue = this.ValidateValue(aValue);
                    const xResult = this.WhenSetValue.Call(aValue);
                    if (xResult !== undefined)
                        aValue = xResult;
                    this.SetInternalValue(aValue);
                    this.ValueChanged(aUpdateBinding);
                }
                if (aUpdateBinding)
                    this.DoUpdateToData();
            }
            HasDefaultValue() {
                return this._Value === this.DefaultValue;
            }
            ResetToDefaultValue() {
                this.Value = this.DefaultValue;
            }
            ValidateValue(aValue) {
                if (aValue === null)
                    throw Error('[null] is not a valid value for property: ' + this.Name);
                if (aValue === undefined)
                    throw Error('[undefined] is not a valid value for property: ' + this.Name);
                return aValue;
            }
            toString() { return this.Value.toString(); }
            SetName(aName) { this._Name = aName; }
            _DefaultValue;
            get DefaultValue() { return this._DefaultValue; }
            get IsDefaultValue() { return this.Value == this._DefaultValue; }
            constructor(aObj, aDefaultValue) {
                this.Object = aObj;
                this._DefaultValue = this.ValidateValue(aDefaultValue);
                this.SetInternalValue(this._DefaultValue);
            }
        }
        Props.Property = Property;
        class String extends Property {
            constructor(aObj, aDefault = '') { super(aObj, aDefault); }
            get HasText() { return Atozed.Stringer.HasText(this.Value); }
            SetValueFromString(aValue) { this.Value = aValue; }
            UpdateFromData() {
                let xVal = this.Binding.Value;
                const xType = typeof xVal;
                if (xVal === null || xVal === undefined) {
                    xVal = '';
                }
                else if (xType === 'string') {
                }
                else if (xType === 'boolean') {
                    xVal = xVal.toString();
                }
                else if (xType === 'number') {
                    xVal = Number.isNaN(xVal) ? '' : xVal.toString();
                }
                else if (xType === 'object') {
                    xVal = xVal.toString();
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
                this.SetValue(xVal, false);
            }
            UpdateToData() {
                const xVal = this.Value;
                const xType = typeof this.Binding.Value;
                if (xType === 'undefined') {
                }
                else if (xVal === null) {
                    this.Binding.Value = null;
                }
                else if (xType === 'string') {
                    this.Binding.Value = xVal;
                }
                else if (xType === 'boolean') {
                    this.Binding.Value = Atozed.Stringer.TrueOrFalse(xVal);
                }
                else if (xType === 'number') {
                    this.Binding.Value = Number(xVal);
                }
                else {
                    throw Error('Cannot convert to bound value of type ' + xType);
                }
            }
        }
        Props.String = String;
        class PropArray extends Property {
            HasDefaultValue() { return this.Value.length === 0; }
            get HasText() { return this.Value.length > 0; }
            constructor(aObj, aDefault = []) { super(aObj, aDefault); }
            toString() { return this.Value.join('\n'); }
            Clear() { this.Value.length = 0; }
            SetInternalValue(aValue) {
                const xChange = () => { this.ValueChanged(); };
                this._Value = Atozed.ObservableArray(xChange, Array.from(aValue));
            }
            IsDifferent(aValue) {
                if (this.Value.length !== aValue.length)
                    return true;
                return this.Value.some((v, i) => v !== aValue[i]);
            }
            GetFingerprint(aValue) {
                let xHash = aValue.length;
                for (const v of aValue) {
                    let h = 0;
                    if (typeof v === 'number') {
                        h = v | 0;
                    }
                    else if (typeof v === 'string') {
                        for (let j = 0; j < v.length; j++) {
                            h = (h * 31 + v.charCodeAt(j)) | 0;
                        }
                    }
                    else if (typeof v === 'boolean') {
                        h = v ? 1 : 0;
                    }
                    else {
                        h = 0;
                    }
                    xHash = ((xHash << 5) - xHash + h) | 0;
                }
                return xHash;
            }
            UpdateFromData() {
                let xVal = this.Binding.Value;
                if (Array.isArray(xVal)) {
                    this.SetValue(xVal, false);
                }
                else {
                    const xType = typeof xVal;
                    if (xType === 'string') {
                        this.SetValue(Atozed.Stringer.SplitLines(xVal), false);
                    }
                }
            }
            UpdateToData() {
                if (Array.isArray(this.Binding.Value)) {
                    this.Binding.Value = this.Value;
                }
                else {
                    const xType = typeof this.Binding.Value;
                    if (xType === 'string') {
                        this.Binding.Value = this.toString();
                    }
                    else {
                        throw Error('Cannot convert bound value of type ' + xType);
                    }
                }
            }
        }
        Props.PropArray = PropArray;
        class StringArray extends PropArray {
            SetValueFromString(aValue) {
                this.Value = Atozed.Stringer.SplitLines(aValue);
            }
            ToStringArray(aValue) {
                return aValue.map(v => v != null ? v.toString() : '');
            }
            IsDifferent(aValue) {
                if (this.Value.length !== aValue.length)
                    return true;
                return this.Value.some((v, i) => v.toString() !== aValue[i]);
            }
            SetInternalValue(aValue) {
                const xChange = () => { this.ValueChanged(); };
                this._Value = Atozed.ObservableArray(xChange, this.ToStringArray(aValue));
            }
        }
        Props.StringArray = StringArray;
        class NumberArray extends PropArray {
            SetValueFromString(aValue) {
                const xStrings = Atozed.Stringer.SplitLines(aValue);
                const xResult = new Array();
                for (const x of xStrings) {
                    xResult.push(Number(x));
                }
                this.Value = xResult;
            }
        }
        Props.NumberArray = NumberArray;
        class Boolean extends Property {
            constructor(aObj, aDefault = false) {
                super(aObj, aDefault);
            }
            UpdateFromData() {
                let xVal = this.Binding.Value;
                const xType = typeof xVal;
                if (xType === 'string') {
                    this.AsString = xVal;
                }
                else {
                    if (xType === 'boolean') {
                    }
                    else if (xType === 'number') {
                        xVal = Number(xVal) !== 0;
                    }
                    else {
                        throw Error('Cannot convert bound from value of type: ' + xType);
                    }
                    this.SetValue(xVal, false);
                }
            }
            UpdateToData() {
                const xType = typeof this.Binding.Value;
                if (xType === 'string') {
                    this.Binding.Value = this.Value.toString();
                }
                else if (xType === 'boolean') {
                    this.Binding.Value = this.Value;
                }
                else if (xType === 'number') {
                    this.Binding.Value = this.Value ? 0 : 1;
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
            }
            get IsTrue() { return this.Value; }
            get IsFalse() { return this.Value === false; }
            SetValueFromString(aValue) {
                this.Value = Atozed.Stringer.TrueOrFalse(aValue);
            }
        }
        Props.Boolean = Boolean;
        class Float extends Property {
            constructor(aObj, aDefault = 0) {
                super(aObj, aDefault);
            }
            UpdateFromData() {
                let xVal = this.Binding.Value;
                const xType = typeof xVal;
                if (xType === 'string') {
                    xVal = Number(xVal);
                }
                else if (xType === 'number') {
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
                this.SetValue(xVal, false);
            }
            UpdateToData() {
                const xType = typeof this.Binding.Value;
                if (xType === 'string') {
                    this.Binding.Value = this.Value.toString();
                }
                else if (xType === 'number') {
                    this.Binding.Value = this.Value;
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
            }
            SetValueFromString(aValue) {
                this.Value = parseFloat(aValue);
            }
        }
        Props.Float = Float;
        class Int extends Property {
            Min;
            Max;
            constructor(aObj, aDefault = 0, aMin = null, aMax = null) {
                super(aObj, aDefault);
                this.Min = aMin;
                this.Max = aMax;
            }
            UpdateFromData() {
                let xVal = this.Binding.Value;
                const xType = typeof xVal;
                if (xType === 'number') {
                }
                else if (xType === 'string') {
                    xVal = Number(xVal);
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
                this.SetValue(xVal, false);
            }
            UpdateToData() {
                const xType = typeof this.Binding.Value;
                if (xType === 'string') {
                    this.Binding.Value = this.Value.toString();
                }
                else if (xType === 'number') {
                    this.Binding.Value = this.Value;
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
            }
            ValidateValue(aValue) {
                aValue = super.ValidateValue(aValue);
                if (!Number.isInteger(aValue))
                    throw Error(this.Name + ': Invalid integer, ' + aValue);
                if (this.Min != null && aValue < this.Min)
                    throw Error(this.Name + ': ' + aValue + ' is less than minimum value of ' + this.Min);
                if (this.Max != null && aValue > this.Max)
                    throw Error(this.Name + ': ' + aValue + ' is more than maximum value of ' + this.Max);
                return aValue;
            }
            SetValueFromString(aValue) {
                this.Value = parseInt(aValue, 10);
            }
        }
        Props.Int = Int;
        class Enum extends Property {
            _Tags = null;
            Enum = null;
            constructor(aObj, aEnum, aDefault = 0, aTags = null) {
                super(aObj, aDefault);
                this._DefaultValue = aDefault;
                this._Tags = aTags;
                this.Enum = aEnum;
                this._Value = this.ValidateValue(this._DefaultValue);
            }
            get Values() {
                return Atozed.ObjUtil.GetEnumStrings(this.Enum);
            }
            UpdateFromData() {
                const xValue = this.Binding.Value;
                if (!Atozed.TypeOf(xValue).IsString)
                    throw Error('Cannot convert from bound value of type ' + typeof (xValue));
                this.AsString = xValue;
            }
            UpdateToData() {
                const xValue = this.Binding.Value;
                if (!Atozed.TypeOf(xValue).IsString)
                    throw Error('Cannot convert to bound value of type ' + typeof (xValue));
                this.Binding.Value = this.toString();
            }
            SetValueFromString(aValue) {
                const xHasText = Atozed.Stringer.HasText(aValue);
                if (xHasText && !Number.isNaN(Number(aValue)))
                    throw Error('Numbers are not a valid value.');
                if (xHasText) {
                    this.Value = Atozed.ObjUtil.EnumFromString(this.Enum, aValue);
                }
                else {
                    this.Value = this.DefaultValue;
                }
            }
            toString() {
                const xResult = this.Enum[this.Value];
                if (!xResult)
                    throw Error('Enum error: ' + this.Value);
                return xResult;
            }
            get Tag() {
                return this._Tags[this.Value];
            }
            ValidateValue(aValue) {
                const xValue = super.ValidateValue(aValue);
                if (xValue === undefined)
                    throw Error('Invalid enum value: ' + aValue);
                return xValue;
            }
        }
        Props.Enum = Enum;
        class DateTime extends Property {
            constructor(aObj, aDefault = null) {
                super(aObj, aDefault);
            }
            GetValue() { return this._Value === null ? null : new Date(this._Value.getTime()); }
            SetInternalValue(aValue) { this._Value = aValue === null ? null : new Date(aValue.getTime()); }
            IsDifferent(aValue) {
                const xValue = this.Value;
                if (xValue === null && aValue !== null)
                    return true;
                if (xValue !== null && aValue === null)
                    return true;
                if (xValue === null && aValue === null)
                    return false;
                return xValue.getTime() !== aValue.getTime();
            }
            ValidateValue(aValue) {
                if (aValue === undefined)
                    throw Error('[undefined] is not a valid value for property: ' + this.Name);
                return aValue;
            }
            UpdateFromData() {
                const xVal = this.Binding.Value;
                const xType = typeof xVal;
                if (xType === 'string') {
                    this.AsString = xVal;
                }
                else if (xVal instanceof Date) {
                    this.Value = xVal;
                }
                else {
                    throw Error('Cannot convert bound from value of type ' + xType);
                }
            }
            UpdateToData() {
                const xVal = this.Value;
                const xType = typeof this.Binding.Value;
                if (xVal === null || xType === 'string') {
                    this.Binding.Value = this.toString();
                }
                else if (this.Binding.Value instanceof Date) {
                    this.Binding.Value = xVal;
                }
                else {
                    throw Error('Cannot convert bound value of type ' + xType);
                }
            }
            toString() {
                if (this.Value)
                    return this.Value.toISOString();
                return '';
            }
            SetValueFromString(aValue) {
                if (aValue === '') {
                    this.Value = null;
                }
                else {
                    this.Value = new Date(aValue);
                }
            }
        }
        Props.DateTime = DateTime;
    })(Props = Atozed.Props || (Atozed.Props = {}));
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Props.js.map