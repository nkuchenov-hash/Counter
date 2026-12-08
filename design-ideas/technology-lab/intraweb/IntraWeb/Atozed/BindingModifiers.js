"use strict";
var Atozed;
(function (Atozed) {
    var Binding;
    (function (Binding) {
        var Modifiers;
        (function (Modifiers_1) {
            class Modifiers {
                static _Items = new Array();
                static Add(aModifier) { this._Items.push(aModifier); }
                static Get(aModifierString, aValue) {
                    const xType = typeof aValue;
                    for (const x of this._Items) {
                        if (x.Match(aModifierString, xType)) {
                            return x;
                        }
                    }
                    throw Error('Unable to find modifier for: ' + aModifierString + ', ' + aValue);
                }
                static Remove(aModifier) {
                    this._Items = this._Items.filter((x) => x !== aModifier);
                }
                static Init() {
                    Modifiers.Add(new Not());
                    Modifiers.Add(new Switch());
                    Modifiers.Add(new Equal());
                    Modifiers.Add(new NotEqual());
                }
            }
            Modifiers_1.Modifiers = Modifiers;
            class Modifier {
                Set(aModifier, aValue) { return null; }
                ;
            }
            Modifiers_1.Modifier = Modifier;
            class Not extends Modifier {
                Match(aModifier, aType) {
                    return aModifier === '!' && aType === 'boolean';
                }
                Get(aModifier, aValue) { return !aValue; }
                Set(aModifier, aValue) { return !aValue; }
            }
            Modifiers_1.Not = Not;
            class Switch extends Modifier {
                Match(aModifier, aType) {
                    return aModifier.toLowerCase().startsWith('switch(') && aModifier.endsWith(')');
                }
                Get(aModifier, aValue) {
                    let xResult;
                    const xValuesText = aModifier.slice(7, -1);
                    const xValues = Atozed.Stringer.Split(xValuesText, ' ', '()').filter(x => x.trim());
                    const xType = Atozed.TypeOf(aValue);
                    if (xType.IsBoolean) {
                        xResult = aValue ? xValues[0] : xValues[1];
                    }
                    else if (xType.IsNumber) {
                        xResult = xValues[aValue];
                    }
                    else {
                        throw Error('Modifier Switch cannot handle type: ' + typeof (aValue));
                    }
                    if (xResult === undefined)
                        xResult = '';
                    return Atozed.Stringer.RemoveBrackets(xResult, '()');
                }
            }
            Modifiers_1.Switch = Switch;
            class Equal extends Modifier {
                Match(aModifier, aType) {
                    return aModifier.startsWith('==');
                }
                Get(aModifier, aValue) {
                    const xCompareValue = Number(aModifier.substring(2));
                    return aValue == xCompareValue;
                }
            }
            Modifiers_1.Equal = Equal;
            class NotEqual extends Modifier {
                Match(aModifier, aType) {
                    return aModifier.startsWith('!=') && aType === 'number';
                }
                Get(aModifier, aValue) {
                    const xCompareValue = Number(aModifier.substring(2));
                    return aValue != xCompareValue;
                }
            }
            Modifiers_1.NotEqual = NotEqual;
            Modifiers.Init();
        })(Modifiers = Binding.Modifiers || (Binding.Modifiers = {}));
    })(Binding = Atozed.Binding || (Atozed.Binding = {}));
})(Atozed || (Atozed = {}));
//# sourceMappingURL=BindingModifiers.js.map