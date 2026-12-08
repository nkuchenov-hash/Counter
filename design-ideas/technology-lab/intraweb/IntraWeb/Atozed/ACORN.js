"use strict";
var Atozed;
(function (Atozed) {
    class AcornArrayObject {
        Type;
        Name;
        Param;
        Object;
    }
    Atozed.AcornArrayObject = AcornArrayObject;
    class AcornDynamicObject {
    }
    Atozed.AcornDynamicObject = AcornDynamicObject;
    class LineParser {
        _IndentSize = 2;
        get IndentSize() { return this._IndentSize; }
        _Index = -1;
        get Index() { return this._Index; }
        get LineNo() { return this._LineNos[this._Index]; }
        _Lines = new Array();
        _LineNos = new Array();
        _Line;
        get Line() { return this._Line; }
        _LineLevel;
        get LineLevel() { return this._LineLevel; }
        _NextLine;
        get NextLine() { return this._NextLine; }
        _NextLineLevel;
        get NextLineLevel() { return this._NextLineLevel; }
        Length;
        constructor(aData) {
            if (aData.startsWith("\uFEFF"))
                aData = aData.substring(1);
            const xLines = aData.split(/(?:\r\n|\r|\n)/);
            if (xLines.length < 1)
                throw Error('Invalid ACORN file.');
            let xBlockSize = 0;
            let xLineNo = 0;
            for (let xLine of xLines) {
                xLineNo++;
                const xTrim = xLine.trim();
                if (xBlockSize) {
                    const xSize = xLine.length - xLine.trimStart().length;
                    if (xSize === xBlockSize - this._IndentSize && xTrim === ']') {
                        xBlockSize = 0;
                        continue;
                    }
                    else if (xSize < xBlockSize) {
                        if (xTrim.startsWith('#'))
                            continue;
                        if (xTrim === '') {
                            xLine = ' '.repeat(xBlockSize);
                        }
                        else {
                            xBlockSize = 0;
                        }
                    }
                }
                else {
                    if (!xTrim.includes(' ') && xTrim.endsWith(':')) {
                        xBlockSize = xLine.length - xLine.trimStart().length + this._IndentSize;
                    }
                    if (xTrim === '')
                        continue;
                    if (xTrim.startsWith('#'))
                        continue;
                }
                this._Lines.push(xLine);
                this._LineNos.push(xLineNo);
            }
            this.Length = this._Lines.length;
            this.Next();
        }
        Throw(aTest, aMsg) {
            if (!aTest)
                return;
            aMsg += '\nClass: ' + LineParser
                + '\nLine No: ' + this.LineNo
                + '\nLine: ' + this.Line
                + '\n';
            throw Error(aMsg);
        }
        GetLine(aIndex) {
            const Throw = (aIf, aMsg) => {
                aMsg += '\nLine No: ' + (aIndex + 1)
                    + '\nLine: ' + xLine.trim();
                if (aIf)
                    throw Error(aMsg);
            };
            const xLine = this._Lines[aIndex];
            Throw(xLine.includes('\t'), 'Illegal tab character found in ACORN file. Please replace tabs with spaces. The parser detected free-range indentation and filed a complaint.');
            const xTrimRight = xLine.trimEnd();
            const xIndent = xTrimRight.length - xTrimRight.trimStart().length;
            return [xLine.trimStart(), xIndent / this._IndentSize];
        }
        ExtractBlock() {
            const xResult = new Array();
            const xBaseSpaces = (this._LineLevel + 1) * this._IndentSize;
            while (this._Index < this._Lines.length - 1) {
                this._Index++;
                const xLine = this._Lines[this._Index];
                const xLTrim = xLine.trimStart();
                const xSpaces = xLine.length - xLTrim.length - xBaseSpaces;
                if (xSpaces < 0) {
                    this._Index--;
                    break;
                }
                xResult.push(xLine.substring(xBaseSpaces));
            }
            return xResult;
        }
        ResetLineInfo() {
            this._Line = null;
            this._LineLevel = 0;
            this._NextLine = null;
            this._NextLineLevel = 0;
        }
        UpdateLineInfo() {
            const xLine = this._Lines[this._Index].trim();
            [this._Line, this._LineLevel] = this.GetLine(this._Index);
            if (this._Index < this.Length - 1) {
                [this._NextLine, this._NextLineLevel] = this.GetLine(this._Index + 1);
            }
        }
        Previous() {
            this.ResetLineInfo();
            if (this._Index === 0)
                return;
            this._Index--;
            this.UpdateLineInfo();
        }
        Next(aBaseLevel = -1) {
            this.ResetLineInfo();
            if (this._Index >= this.Length - 1)
                return false;
            this._Index++;
            this.UpdateLineInfo();
            if (aBaseLevel > -1) {
                const xSubLevel = this.LineLevel - aBaseLevel;
                if (xSubLevel < 0) {
                    this.Previous();
                    return false;
                }
                else if (xSubLevel === 0) {
                    if (this.Line !== ']')
                        this.Previous();
                    return false;
                }
            }
            return true;
        }
        Get(aIndex) {
            return this._Lines[aIndex];
        }
    }
    Atozed.LineParser = LineParser;
    class ACORN {
        ExtendedErrorText = true;
        Lines;
        CheckVersion(aHave, aNeed, aText) {
            if (aHave > aNeed)
                throw Error('Unsuported ' + aText + ' version.\r\nHave: ' + aHave + '\r\nNeed: ' + aNeed);
        }
        CheckSubType(aValue, aVer, aParams) { }
        Parse(aData, aObj = null) {
            this.Lines = new LineParser(aData);
            const xHeader = this.Lines.Line.toUpperCase().split(' ');
            this.Throw(xHeader[0] !== 'ACORN', 'No ACORN header found.');
            this.CheckVersion(Number(xHeader[1]), 1, 'ACORN');
            if (xHeader.length > 2)
                this.CheckSubType(xHeader[2], Number(xHeader[3]), xHeader.slice(4));
            let xEmbeddedArray = false;
            let xResult = aObj;
            this.Lines.Next();
            const xRootLine = this.Lines.Line;
            if (xResult == null) {
                const xParamParts = Atozed.Stringer.TwoSplit(xRootLine, ' ');
                const xNameParts = Atozed.Stringer.TwoSplit(xParamParts[0], ':');
                let xClass = xNameParts[0];
                let xName = xNameParts.length > 1 ? xNameParts[1] : null;
                const xParam = xParamParts.length > 1 ? xParamParts[1] : null;
                if (xNameParts.length > 1) {
                    xClass = xNameParts[0];
                    xName = xNameParts[1];
                }
                xEmbeddedArray = xClass.endsWith('[]');
                if (xEmbeddedArray)
                    xClass = xClass.slice(0, -2);
                xResult = this.CreateRootObj(xClass, xName, xParam);
            }
            this.SetRootObj(xResult);
            if (xEmbeddedArray) {
                this.ParsingObjArray(xResult);
                this.ObjectComplete(xResult);
            }
            else {
                this.ParsingObject(xResult);
            }
            return xResult;
        }
        CreateListItemObj(aClassName, aName = null) {
            return new AcornDynamicObject();
        }
        CreateRootObj(aClassName, aName = null, aParam = null) {
            return new AcornDynamicObject();
        }
        GetPropObj(aParent, aPropName) {
            if (aParent instanceof AcornDynamicObject) {
                const xResult = new AcornDynamicObject();
                aParent[aPropName] = xResult;
                return xResult;
            }
            else {
                const xResult = this.EnsurePropExists(aParent, aPropName);
                return xResult;
            }
        }
        _RootObj = null;
        SetRootObj(aObj) {
            this._RootObj = aObj;
        }
        EnsurePropExists(aObj, aName) {
            const xResult = aObj[aName];
            this.Throw(xResult === undefined, 'Property not found: ' + aName);
            return xResult;
        }
        ParsingSetPropInner(aObj, aName, aValue) {
            return false;
        }
        ParsingSetProp(aObj, aName, aValue) {
            let xParts = aName.split('.');
            while (xParts.length > 1) {
                const xName = xParts[0];
                if (aObj[xName] === undefined) {
                    this.Throw(aObj instanceof AcornDynamicObject === false, aName + ' (' + xName + ') property is undefined or missing.');
                    aObj[xName] = new AcornDynamicObject();
                }
                aObj = aObj[xName];
                this.Throw(!aObj, aName + ' ' + xName + ' property is null.');
                xParts = xParts.slice(1);
            }
            aName = xParts[0];
            if (aObj instanceof AcornDynamicObject) {
                aObj[aName] = aValue;
            }
            else {
                this.EnsurePropExists(aObj, aName);
                if (this.ParsingSetPropInner(aObj, aName, aValue) === false) {
                    Atozed.ObjUtil.SetProperty(aObj, aName, aValue);
                }
            }
        }
        ParsingListGet(aParent, aPropName) {
            if (!aPropName)
                aPropName = 'Items';
            let xArray;
            if (aParent[aPropName] === undefined) {
                if (aParent instanceof AcornDynamicObject === false) {
                    this.EnsurePropExists(aParent, aPropName);
                }
                xArray = new Array();
                aParent[aPropName] = xArray;
            }
            else {
                xArray = aParent[aPropName];
            }
            return xArray;
        }
        ParsingListAdd(aParent, aList, aItemType, aItemName, aItemParam) {
            if (!aList)
                aList = this.ParsingListGet(aParent);
            const xItem = new AcornArrayObject();
            xItem.Type = aItemType;
            xItem.Name = aItemName;
            xItem.Param = aItemParam;
            xItem.Object = this.CreateListItemObj(aItemType, aItemName);
            aList.push(xItem);
            return xItem.Object;
        }
        ParsingObjArray(aParent, aItemName = '', aObjType) {
            const xList = this.ParsingListGet(aParent, aItemName);
            const xBaseLevel = this.Lines.LineLevel;
            while (this.Lines.Next(xBaseLevel)) {
                this.ParseObjLine(aParent, xList, aObjType);
            }
            this.ObjectComplete(xList);
        }
        ParseObjLine(aParent, aList, aObjType) {
            const xLine = this.Lines.Line;
            let xPrefix;
            let xLineParam;
            if (aObjType) {
                xPrefix = aObjType;
                xLineParam = xLine;
            }
            else {
                const xPrefixAndParam = Atozed.Stringer.TwoSplit(xLine, ' ');
                xPrefix = xPrefixAndParam[0];
                xLineParam = xPrefixAndParam.length > 1 ? xPrefixAndParam[1] : null;
            }
            this.Throw(xPrefix.endsWith(';'), 'Old syntax, ; terminators no longer required or supported.');
            let xType = null;
            let xEmbeddedArray = false;
            const xParts = Atozed.Stringer.TwoSplit(xPrefix, ':');
            let xClass = xParts[0];
            const xName = xParts[1] ? xParts[1] : null;
            if (xClass.endsWith(']')) {
                const xPrefixAndType = Atozed.Stringer.TwoSplit(xClass.slice(0, -1), '[');
                xClass = xPrefixAndType[0];
                xType = xPrefixAndType[1] ? xPrefixAndType[1] : null;
                xEmbeddedArray = true;
            }
            const xObj = this.ParsingListAdd(aParent, aList, xClass, xName, xLineParam);
            if (xEmbeddedArray) {
                this.ParsingObjArray(xObj, '', xType);
            }
            else if (this.Lines.NextLineLevel > this.Lines.LineLevel) {
                this.ParsingObject(xObj);
            }
            else {
                this.ObjectComplete(xObj);
            }
        }
        ObjectComplete(aObj) { }
        GetLine(aLineNo) {
            const xLine = this.Lines.Get(aLineNo);
            const xTrim = xLine.trimEnd();
            const xIndent = xTrim.length - xTrim.trimStart().length;
            return [xLine.trim(), xIndent];
        }
        ParsingObject(aObj) {
            const xBaseLevel = this.Lines.LineLevel;
            while (this.Lines.Next(xBaseLevel)) {
                const xLine = this.Lines.Line;
                const xNoSpaces = !xLine.includes(' ');
                if (xNoSpaces && xLine.endsWith(':')) {
                    const xPropName = xLine.slice(0, -1);
                    const xValue = this.Lines.ExtractBlock().join('\r\n');
                    this.ParsingSetProp(aObj, xPropName, xValue);
                }
                else if (xNoSpaces && xLine.endsWith('.')) {
                    const xObj = this.GetPropObj(aObj, xLine.slice(0, -1));
                    this.ParsingObject(xObj);
                }
                else {
                    const xColonIdx = xLine.indexOf(': ');
                    const xSpaceIdx = xLine.indexOf(' ');
                    if (xColonIdx > -1 && xSpaceIdx >= xColonIdx) {
                        const xParts = Atozed.Stringer.HalveIdx(xLine, xColonIdx, 2);
                        if (xParts.length > 1)
                            this.ParsingSetProp(aObj, xParts[0], xParts[1]);
                    }
                    else if (xNoSpaces && xLine.endsWith('[]')) {
                        const xPropName = xLine.slice(0, -2);
                        this.ParsingObjArray(aObj, xPropName);
                    }
                    else {
                        this.ParseObjLine(aObj);
                    }
                }
            }
            this.ObjectComplete(aObj);
        }
        Throw(aTest, aMsg, aClass = 'ACORN') {
            if (!aTest)
                return;
            if (this.ExtendedErrorText) {
                aMsg += '\nClass: ' + aClass;
                if (this.Lines && this.Lines.LineNo) {
                    aMsg += '\nLine No: ' + this.Lines.LineNo
                        + '\nLine: ' + this.Lines.Line;
                }
                aMsg += '\n';
            }
            throw Error(aMsg);
        }
    }
    Atozed.ACORN = ACORN;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=ACORN.js.map