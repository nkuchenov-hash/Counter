"use strict";
var Atozed;
(function (Atozed) {
    class Type {
        IsBoolean;
        IsObject;
        IsNumber;
        IsString;
        IsSymbol;
        IsBigInt;
        IsFunction;
        constructor(aValue) {
            const xType = typeof (aValue);
            this.IsBoolean = xType === 'boolean';
            this.IsObject = xType === 'object';
            this.IsNumber = xType === 'number';
            this.IsString = xType === 'string';
            this.IsSymbol = xType === 'symbol';
            this.IsBigInt = xType === 'bigint';
            this.IsFunction = xType === 'function';
        }
    }
    Atozed.Type = Type;
    function TypeOf(aValue) {
        return new Type(aValue);
    }
    Atozed.TypeOf = TypeOf;
    class HTML {
        static Encode(aText) {
            let x = aText;
            x = x.replace(/[&]/gm, '&amp;');
            x = x.replace(/["]/gm, '&quot;');
            x = x.replace(/[']/gm, '&apos;');
            x = x.replace(/[<]/gm, '&lt;');
            x = x.replace(/[>]/gm, '&gt;');
            x = x.replace(/(?:\r\n|\r|\n)/gm, '<br>');
            return x;
        }
    }
    Atozed.HTML = HTML;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Core.js.map