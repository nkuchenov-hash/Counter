"use strict";
var Atozed;
(function (Atozed) {
    class ObjUtil {
        static Root() {
            return (typeof window === 'undefined') ? global : window;
        }
        static GetEnumStrings(aEnum) {
            return Object.keys(aEnum).filter(aKey => Number.isNaN(Number(aKey)));
        }
        static Compare(a, b) {
            if (typeof (a) === 'number' && typeof (b) === 'number') {
                return a - b;
            }
            else if (typeof (a) === 'string' && typeof (b) === 'string') {
                return a.localeCompare(b);
            }
            throw Error('Cannot compare ' + typeof (a) + ' and ' + typeof (b));
        }
        static GetJsClass(aInst) {
            return Object.getPrototypeOf(aInst).constructor;
        }
        static EnumFromString(aEnum, aVal, aCaseMatters = false) {
            const xStrings = this.GetEnumStrings(aEnum);
            if (aVal === null && xStrings.indexOf(null) > -1)
                return null;
            if (aCaseMatters) {
                if (xStrings.indexOf(aVal) >= 0)
                    return aEnum[aVal];
            }
            else {
                const xVal = aVal.toLowerCase();
                for (const xString of xStrings) {
                    if (xString && xVal === xString.toLowerCase()) {
                        return aEnum[xString];
                    }
                }
            }
            throw Error('Invalid value: ' + aVal);
        }
        static SetProperty(aObj, aName, aValue) {
            const xCurrVal = aObj[aName];
            const xDestType = typeof xCurrVal;
            if (xDestType === 'number') {
                const xVal = Number(aValue);
                if (Number.isNaN(xVal))
                    throw Error('[' + aName + '] Invalid numeric value: ' + aValue);
                aObj[aName] = xVal;
            }
            else if (xDestType === 'boolean') {
                aObj[aName] = Atozed.Stringer.TrueOrFalse(aValue);
            }
            else if (xDestType === 'string') {
                aObj[aName] = aValue;
            }
            else if (xCurrVal === null || xCurrVal === undefined) {
                const xValNum = Number(aValue);
                if (Number.isNaN(xValNum)) {
                    aObj[aName] = aValue;
                }
                else {
                    aObj[aName] = xValNum;
                }
            }
            else if (Array.isArray(xCurrVal)) {
                const xTarget = xCurrVal;
                const xItems = Atozed.Stringer.SplitLines(aValue);
                xTarget.length = 0;
                for (const xItem of xItems) {
                    xTarget.push(xItem);
                }
            }
            else {
                throw Error('Unhandled property type.');
            }
        }
        static InheritsFrom(aClass, aSuper) {
            let xProto = aClass;
            while (xProto) {
                xProto = Object.getPrototypeOf(xProto);
                if (xProto === aSuper)
                    return true;
            }
            return false;
        }
        static GetPropNames(aClass, aIncludeParentProps) {
            let xClass;
            if (typeof aClass === 'function') {
                xClass = new aClass();
            }
            else {
                xClass = aClass;
            }
            let xResult = Object.keys(xClass);
            if (!aIncludeParentProps) {
                const xBase = new (Object.getPrototypeOf(xClass.constructor))();
                const xBasePropNames = Object.keys(xBase);
                xResult = xResult.filter(q => xBasePropNames.indexOf(q) === -1);
            }
            return xResult;
        }
        static InheritsFromOrIs(aClassDef, aSuperDef) {
            return (aClassDef === aSuperDef || this.InheritsFrom(aClassDef, aSuperDef));
        }
        static CopyObj(aSrc, aDest) {
            for (const xPropName in aDest) {
                if (aSrc[xPropName] !== undefined) {
                    aDest[xPropName] = aSrc[xPropName];
                    delete aSrc[xPropName];
                }
            }
            for (const xPropName in aSrc) {
                throw Error('Unknown property: ' + xPropName);
            }
        }
        static FindClass(aClassName, aNS = null, aMustExist = true) {
            if (!aNS)
                aNS = Atozed.ObjUtil.Root();
            const xParts = aClassName.split('.');
            let xClass = aNS;
            for (const xPart of xParts) {
                xClass = ObjUtil.FindProp(xClass, xPart);
                if (!xClass)
                    break;
            }
            if (aMustExist && !xClass)
                throw Error('Class not found: ' + aClassName);
            return xClass;
        }
        static FindProp(aObj, aPropName) {
            aPropName = aPropName.toLowerCase();
            for (const xPropName in aObj) {
                if (xPropName.toLowerCase() === aPropName) {
                    return aObj[xPropName];
                }
            }
            return undefined;
        }
        static GetFunctionNames(aObj, aPrefix = null) {
            const xResult = new Array();
            while (aObj = Reflect.getPrototypeOf(aObj)) {
                for (const xKey of Object.getOwnPropertyNames(aObj)) {
                    if (typeof aObj[xKey] === 'function' && (aPrefix === null || xKey.startsWith(aPrefix))) {
                        xResult.push(xKey);
                    }
                }
            }
            return xResult;
        }
    }
    Atozed.ObjUtil = ObjUtil;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=ObjUtil.js.map