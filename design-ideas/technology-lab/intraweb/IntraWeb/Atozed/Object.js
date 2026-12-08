"use strict";
var Atozed;
(function (Atozed) {
    class AZObject {
        PropertyChanged(aProp, aServer = true) { }
        get ClassName() { return this.constructor.name; }
        InitPropNames() {
            for (const xPropName in this) {
                if (!xPropName.startsWith('_')) {
                    const xProp = this[xPropName];
                    if (xProp instanceof Atozed.Props.Property) {
                        xProp.SetName(xPropName);
                    }
                }
            }
        }
        CopyTo(aDest) {
            for (const xName in this) {
                const xProp = this[xName];
                if (xProp instanceof Atozed.Props.Property) {
                    const xDestProp = aDest[xName];
                    xDestProp.Value = xProp.Value;
                    xDestProp.BindingExpression = xProp.BindingExpression;
                }
            }
        }
        DoUpdateFromData() {
            for (const xPropName in this) {
                const xProp = this[xPropName];
                if (xProp instanceof Atozed.Props.Property) {
                    xProp.DoUpdateFromData();
                }
            }
        }
        Load(aSrc) {
            if (!aSrc)
                return;
            const xDestPropNames = {};
            for (const xName in this) {
                if (xName.startsWith('_'))
                    continue;
                xDestPropNames[xName.toUpperCase()] = xName;
            }
            for (const xSrcPropName in aSrc) {
                const xDestPropName = xDestPropNames[xSrcPropName.toUpperCase()];
                if (!xDestPropName)
                    throw Error(`Property ${xSrcPropName} not found in destination.`);
                const xThisAny = this;
                const xDestVal = xThisAny[xDestPropName];
                const xDestType = typeof xDestVal;
                const xSrcVal = aSrc[xSrcPropName];
                if (xDestVal instanceof Atozed.Props.Property) {
                    xDestVal.AsString = xSrcVal;
                }
                else if (xDestVal instanceof AZObject) {
                    if (typeof xSrcVal !== 'object')
                        throw Error(`Source property ${xSrcPropName} is not an object.`);
                    xDestVal.Load(xSrcVal);
                }
                else if (xDestType === 'number') {
                    xThisAny[xDestPropName] = Number(xSrcVal);
                }
                else if (xDestType === 'boolean') {
                    xThisAny[xDestPropName] = Atozed.Stringer.TrueOrFalse(xSrcVal);
                }
                else if (xDestType === 'string') {
                    xThisAny[xDestPropName] = xSrcVal;
                }
                else {
                    throw Error('Cannot copy to ' + xDestType + ' property.');
                }
            }
        }
    }
    Atozed.AZObject = AZObject;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Object.js.map