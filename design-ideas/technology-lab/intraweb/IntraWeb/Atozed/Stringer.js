"use strict";
var Atozed;
(function (Atozed) {
    class Stringer {
        static ScanTill(aSearch, aStopChars, aStart) {
            for (let i = aStart; i < aSearch.length; i++) {
                if (aStopChars.indexOf(aSearch[i]) > -1) {
                    return i;
                }
            }
            return -1;
        }
        static Same(aVal1, aVal2) {
            return aVal1.toUpperCase() === aVal2.toUpperCase();
        }
        static FirstLine(aText) {
            let xResult = '';
            const i = aText.indexOf('\n');
            if (i > 0) {
                xResult = aText.substring(0, i);
                if (xResult.endsWith('\r')) {
                    xResult = xResult.slice(-1);
                }
            }
            return xResult;
        }
        static RemoveBrackets(aValue, aBrackets) {
            if (aValue.startsWith(aBrackets[0]) && aValue.endsWith(aBrackets[1])) {
                return aValue.slice(1, -1);
            }
            return aValue;
        }
        static Split(aValue, aSplit, aBrackets) {
            const xParts = new Array();
            let xPart = '';
            let xLevel = 0;
            for (const x of aValue) {
                if (x === aBrackets[0]) {
                    xLevel++;
                }
                else if (x === aBrackets[1]) {
                    xLevel--;
                }
                if (xLevel === 0 && x === aSplit) {
                    xParts.push(xPart);
                    xPart = '';
                }
                else {
                    xPart += x;
                }
            }
            if (xPart)
                xParts.push(xPart);
            return xParts;
        }
        static TwoSplit(aValue, aDelim) {
            const i = aValue.indexOf(aDelim);
            if (i > -1)
                return this.HalveIdx(aValue, i, aDelim.length);
            return new Array(aValue);
        }
        static TwoSplitFromEnd(aValue, aDelim) {
            const i = aValue.lastIndexOf(aDelim);
            if (i > -1)
                return this.HalveIdx(aValue, i, aDelim.length);
            return new Array(aValue);
        }
        static HalveIdx(aValue, aIdx, aDelimSize = 1) {
            const xResult = new Array();
            if (aIdx === -1) {
                xResult.push(aValue);
            }
            else {
                xResult.push(aValue.substring(0, aIdx));
                xResult.push(aValue.substring(aIdx + aDelimSize));
            }
            return xResult;
        }
        static SplitLines(aValue) {
            return aValue.split(/\r?\n|\r/);
        }
        static HasText(aValue) {
            return aValue && aValue.trim() !== '';
        }
        static EOLsToSpaces(aValue) {
            const xResult = aValue.replace(/\r/g, '');
            return xResult.replace(/\n/g, ' ');
        }
        static TrueOrFalse(aValue) {
            const xVal = aValue.toLowerCase();
            if (xVal === 'true') {
                return true;
            }
            else if (xVal === 'false') {
                return false;
            }
            throw Error('Invalid boolean value: ' + aValue);
        }
    }
    Atozed.Stringer = Stringer;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Stringer.js.map