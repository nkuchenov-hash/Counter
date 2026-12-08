"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Tester {
        static Fail() { throw Error('Fail!'); }
        static ToString(aValue) {
            if (typeof aValue === 'string')
                return aValue;
            if (aValue instanceof Atozed.Props.String)
                return aValue.Value;
            if (aValue instanceof Atozed.Props.StringArray)
                return aValue.AsString;
            if (Array.isArray(aValue))
                return aValue.map(q => String(q)).join('\n');
            throw Error('Unknown type');
        }
        static Test(aVal1, aVal2) {
            const xVal1 = this.ToString(aVal1);
            const xVal2 = this.ToString(aVal2);
            if (xVal1 !== xVal2)
                this.Fail();
        }
        static FailIf(aValue) {
            if (aValue)
                this.Fail();
        }
        static TestLayout(aLayout) {
            for (const xCell of aLayout) {
                const xCtrl = xCell.Control;
                if (xCtrl.IsLayout) {
                    this.TestLayout(xCell.Control);
                }
                const xTag = xCtrl.Tag.Value;
                if (xTag) {
                    if (xCtrl instanceof IntraWeb.Controls.Text) {
                        this.Test(xTag, xCtrl.Root.innerHTML);
                    }
                }
            }
        }
    }
    IntraWeb.Tester = Tester;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Tester.js.map