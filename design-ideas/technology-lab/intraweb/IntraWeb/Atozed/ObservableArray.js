"use strict";
var Atozed;
(function (Atozed) {
    function ObservableArray(aOnChangeFunc, aData = []) {
        return new Proxy(aData, {
            set(aTarget, aProp, aValue, aReceiver) {
                aOnChangeFunc();
                return Reflect.set(aTarget, aProp, aValue, aReceiver);
            }
        });
    }
    Atozed.ObservableArray = ObservableArray;
    class ObservableArrayOld {
        _InternalArray = new Array();
        _IsLocked = false;
        Lock() { this._IsLocked = true; }
        CheckLock() {
            if (this._IsLocked)
                throw Error('Array is locked. No modifications are permitted.');
        }
        Contains(aValue) { return this._InternalArray.indexOf(aValue) >= 0; }
        IndexOf(aSearch, aFromIndex) { return this._InternalArray.indexOf(aSearch, aFromIndex); }
        Includes(aSearch, aFromIndex) { return this._InternalArray.includes(aSearch, aFromIndex); }
        DoChanged() {
            if (this.OnChanged)
                this.OnChanged(this);
        }
        OnChanged;
        *[Symbol.iterator]() {
            let i = 0;
            while (i < this._InternalArray.length) {
                yield this._InternalArray[i];
                i++;
            }
        }
        Get(aIndex) { return this._InternalArray[aIndex]; }
        Set(aIndex, aValue) {
            this.CheckLock();
            this._InternalArray[aIndex] = aValue;
            this.DoChanged();
        }
        SetArray(aArray) {
            const xSame = this._InternalArray.length === aArray.length && this._InternalArray.every((v, i) => v === aArray[i]);
            if (xSame)
                return;
            this.CheckLock();
            this._InternalArray.length = 0;
            this._InternalArray.push(...aArray);
            this.DoChanged();
        }
        GetArray() {
            const xResult = new Array;
            xResult.push(...this._InternalArray);
            return xResult;
        }
        Clear() {
            this.CheckLock();
            this._InternalArray.length = 0;
            this.DoChanged();
        }
        Join(separator) {
            return this._InternalArray.join(separator);
        }
        Slice(start, end) {
            return this._InternalArray.slice(start, end);
        }
        Map(callbackfn, thisArg) {
            return this._InternalArray.map(callbackfn);
        }
        get Length() {
            return this._InternalArray.length;
        }
        set Length(aValue) {
            this._InternalArray.length = aValue;
        }
        Push(...items) {
            this.CheckLock();
            const xResult = this._InternalArray.push(...items);
            this.DoChanged();
            return xResult;
        }
        Pop() {
            this.CheckLock();
            const xResult = this._InternalArray.pop();
            this.DoChanged();
            return xResult;
        }
        Shift() {
            this.CheckLock();
            const xResult = this._InternalArray.shift();
            this.DoChanged();
            return xResult;
        }
        Unshift(...items) {
            this.CheckLock();
            const xResult = this._InternalArray.unshift(...items);
            this.DoChanged();
            return xResult;
        }
    }
    Atozed.ObservableArrayOld = ObservableArrayOld;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=ObservableArray.js.map