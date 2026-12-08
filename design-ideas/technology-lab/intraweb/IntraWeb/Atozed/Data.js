"use strict";
var Atozed;
(function (Atozed) {
    var Data;
    (function (Data) {
        let SortOrder;
        (function (SortOrder) {
            SortOrder[SortOrder["None"] = 0] = "None";
            SortOrder[SortOrder["Asc"] = 1] = "Asc";
            SortOrder[SortOrder["Desc"] = 2] = "Desc";
        })(SortOrder = Data.SortOrder || (Data.SortOrder = {}));
        class Cursor {
            Data;
            constructor(aData = null) {
                this.Data = aData;
            }
        }
        Data.Cursor = Cursor;
        class RowTracker {
            _Orig = null;
            get Orig() { return this._Orig; }
            Row;
            constructor(aData) {
                this.Row = aData;
            }
            Commit() {
                this._Orig = JSON.parse(JSON.stringify(this.Row));
            }
            Rollback() {
                this.Row = JSON.parse(JSON.stringify(this._Orig));
            }
            HasChanges() {
                if (this.Orig === null)
                    return true;
                for (const xField in this.Orig) {
                    if (this.Orig[xField] !== this.Row[xField]) {
                        return true;
                    }
                }
                return false;
            }
            GetChanges() {
                if (this.Orig === null)
                    return this.Row;
                let xResult = null;
                for (const xField in this.Orig) {
                    if (this.Orig[xField] !== this.Row[xField]) {
                        if (!xResult)
                            xResult = {};
                        xResult[xField] = this.Row[xField];
                    }
                }
                return xResult;
            }
        }
        Data.RowTracker = RowTracker;
        class Dataset {
            _JsonArray = new Array();
            get JsonArray() { return this._JsonArray; }
            _Version = 0;
            get Version() { return this._Version; }
            _URL = null;
            _Trackers = new Array();
            get Trackers() { return this._Trackers; }
            _DeletedRows = new Array();
            get DeletedRows() { return this._DeletedRows; }
            Cursor = new Cursor();
            RowDefaults = null;
            KeyName = '';
            get Count() { return this._Trackers.length; }
            _Subscribers = new Array();
            Subscribe(aSubscriber) {
                this._Subscribers.push(aSubscriber);
            }
            Unsubscribe(aSubscriber) {
                const xIndex = this._Subscribers.indexOf(aSubscriber);
                if (xIndex !== -1)
                    this._Subscribers.splice(xIndex, 1);
            }
            NotifySubscribers(aEventName, ...aArgs) {
                aArgs.unshift(this);
                for (const x of this._Subscribers) {
                    const xFunc = x['WhenData' + aEventName];
                    if (xFunc)
                        xFunc.apply(x, aArgs);
                }
            }
            HasChanges() {
                for (const xTracker of this.Trackers) {
                    if (xTracker.HasChanges())
                        return true;
                }
                return false;
            }
            GetChanges() {
                const xResult = new Array();
                for (const xTracker of this.Trackers) {
                    const xRow = xTracker.GetChanges();
                    if (xRow) {
                        if (this.KeyName)
                            xRow[this.KeyName] = xTracker.Row[this.KeyName];
                        xResult.push(xRow);
                    }
                }
                return xResult.length > 0 ? xResult : null;
            }
            get Row() {
                return this.Cursor.Data;
            }
            set Row(aData) {
                if (this.Cursor.Data !== aData) {
                    this.Cursor.Data = aData;
                    this.NotifySubscribers('SelectionChanged');
                }
            }
            get Key() {
                return this.GetKeyValue(this.Cursor.Data);
            }
            set Key(aValue) {
                this.Row = this.RowByKey(aValue);
            }
            get Index() {
                return this.IndexOfRow(this.Cursor.Data);
            }
            set Index(aIdx) {
                let xRow = null;
                if (aIdx >= 0)
                    xRow = this.RowByIndex(aIdx);
                this.Row = xRow;
            }
            Commit() {
                this._DeletedRows = new Array();
                for (const x of this._Trackers) {
                    x.Commit();
                }
            }
            Rollback() {
                for (const x of this._Trackers) {
                    x.Rollback();
                }
                for (const x of this._DeletedRows) {
                    this._Trackers.push(x);
                }
                this._DeletedRows = new Array();
            }
            Clear() {
                this._Trackers = new Array();
                this._DeletedRows = new Array();
                this.Cursor.Data = null;
            }
            LoadJSON(aText) {
                let xLoadData = new Array();
                if (aText) {
                    const xData = JSON.parse(aText);
                    if (xData.constructor === Array) {
                        xLoadData = xData;
                    }
                    else {
                        xLoadData = new Array(xData);
                    }
                }
                this.Load(xLoadData);
            }
            Load(aData, aAppend = false) {
                this._Version++;
                if (!aAppend) {
                    this._JsonArray = new Array();
                    this.Clear();
                }
                for (const xRow of aData) {
                    this.AddRowInternal(xRow);
                }
                if (!aAppend) {
                    this.Cursor.Data = null;
                    if (this.Count > 0) {
                        if (!this.KeyName) {
                            const xRow1 = this._JsonArray[0];
                            if (xRow1.id)
                                this.KeyName = 'id';
                            if (xRow1.Id)
                                this.KeyName = 'Id';
                            if (xRow1.ID)
                                this.KeyName = 'ID';
                        }
                        this.Index = 0;
                    }
                }
                this.Commit();
                this.NotifySubscribers('Loaded');
            }
            MoveFirst() {
                this.Index = 0;
            }
            MovePrior() {
                if (this.BOF)
                    return false;
                this.Index = this.Index - 1;
                return true;
            }
            MoveNext() {
                if (this.EOF)
                    return false;
                this.Index = this.Index + 1;
                return true;
            }
            MoveLast() {
                this.Index = this.Count - 1;
            }
            get BOF() {
                if (this.Count === 0)
                    return true;
                return this.Index === 0;
            }
            get EOF() {
                if (this.Count === 0)
                    return true;
                return this.Index === this.Count - 1;
            }
            GetKeyValue(aData) {
                if (!this.KeyName)
                    throw Error('KeyName is not specified.');
                return aData[this.KeyName];
            }
            CheckURL() {
                if (!this._URL)
                    throw Error('No URL has been set.');
            }
            GetURL(aID) {
                this.CheckURL();
                return this._URL + aID;
            }
            CreateHTTP() {
                const xResult = new Atozed.HTTP();
                xResult.ContentType = 'application/json';
                xResult.CacheBuster = false;
                return xResult;
            }
            RowByKey(aValue) {
                let xData = null;
                if (this.KeyName) {
                    xData = this._Trackers.find((x) => x.Row[this.KeyName] == aValue);
                }
                else {
                    xData = this._Trackers.find((x) => x.Row.ID == aValue || x.Row.id == aValue);
                }
                if (!xData)
                    throw Error('No data found for key: ' + aValue);
                return xData.Row;
            }
            *[Symbol.iterator]() {
                let i = 0;
                while (i < this._Trackers.length) {
                    yield this._Trackers[i];
                    i++;
                }
            }
            RowByIndex(aIdx) {
                return this.GetTrackerByIndex(aIdx).Row;
            }
            KeyByIndex(aIdx) {
                return this.GetKeyValue(this.GetTrackerByIndex(aIdx).Row);
            }
            IndexOfRow(aData = null) {
                for (let i = 0; i < this._Trackers.length; i++) {
                    if (this._Trackers[i].Row === aData) {
                        return i;
                    }
                }
                return -1;
            }
            Sort(aField, aOrder = Atozed.Data.SortOrder.Asc) {
                if (aOrder === Atozed.Data.SortOrder.None)
                    return;
                if (aOrder === Atozed.Data.SortOrder.Asc) {
                    this._Trackers.sort((a, b) => Atozed.ObjUtil.Compare(a.Row[aField], b.Row[aField]));
                    this._JsonArray.sort((a, b) => Atozed.ObjUtil.Compare(a[aField], b[aField]));
                }
                else if (aOrder === Atozed.Data.SortOrder.Desc) {
                    this._Trackers.sort((a, b) => Atozed.ObjUtil.Compare(b.Row[aField], a.Row[aField]));
                    this._JsonArray.sort((a, b) => Atozed.ObjUtil.Compare(b[aField], a[aField]));
                }
                else {
                    throw Error(`Unknown SortOrder specified: ${Atozed.Data.SortOrder[aOrder]}`);
                }
            }
            AddRow(aData = {}, aSelectIt = true) {
                this._Version++;
                this.AddRowInternal(aData);
                this.NotifySubscribers('RowAdded', aData);
                if (aSelectIt)
                    this.Row = aData;
            }
            AddRowInternal(aData) {
                if (this.KeyName && aData[this.KeyName] === undefined) {
                    aData[this.KeyName] = this.GetNewClientKey();
                }
                if (this.RowDefaults) {
                    for (const xName in this.RowDefaults) {
                        if (aData[xName] === undefined)
                            aData[xName] = this.RowDefaults[xName];
                    }
                }
                const xDataRow = new RowTracker(aData);
                this._Trackers.push(xDataRow);
                this._JsonArray.push(aData);
            }
            GetNewClientKey() {
                if (!this.KeyName)
                    throw Error('KeyName is not specified.');
                let xResult = 0;
                for (const xTracker of this.Trackers) {
                    const xRowKey = Number(xTracker.Row[this.KeyName]);
                    if (xRowKey < 0)
                        xResult = xRowKey;
                }
                return xResult - 1;
            }
            DeleteRow(aData = null) {
                if (!aData)
                    aData = this.Row;
                this._Version++;
                const i = this.IndexOfRow(aData);
                const xDeletedTracker = this._Trackers[i];
                this._Trackers.splice(i, 1);
                this._JsonArray.splice(i, 1);
                this._DeletedRows.push(xDeletedTracker);
            }
            static CloneRow(aData) {
                return JSON.parse(JSON.stringify(aData));
            }
            GetTrackerByIndex(aIdx) {
                if (aIdx < 0 && aIdx >= this._Trackers.length)
                    throw Error('Index out of bounds. Cannot select row.');
                return this._Trackers[aIdx];
            }
            GetTrackerByRow(aData = null) {
                return this._Trackers[this.IndexOfRow(aData)];
            }
        }
        Data.Dataset = Dataset;
    })(Data = Atozed.Data || (Atozed.Data = {}));
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Data.js.map