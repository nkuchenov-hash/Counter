"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Props;
    (function (Props) {
        class ControlRef extends Atozed.Props.String {
        }
        Props.ControlRef = ControlRef;
        class ObjectName extends Atozed.Props.String {
            _ParentIsControl;
            constructor(aObj, aDefaultValue = '') {
                super(aObj, aDefaultValue);
                this._ParentIsControl = aObj instanceof IntraWeb.Control;
            }
            ValidateValue(aValue) {
                aValue = super.ValidateValue(aValue);
                if (aValue) {
                    if (/^[0-9]/.test(aValue))
                        throw new Error('Identifers cannot start with numbers: ' + aValue);
                    if (!(/^[A-Za-z_][A-Za-z0-9_]*$/.test(aValue)))
                        throw Error('Identifier includes illegal characters: ' + aValue);
                }
                return aValue;
            }
            SetValue(aValue, aUpdateBinding = true) {
                if (this._ParentIsControl) {
                    const xCtrl = this.Object;
                    const xOldName = this.Value;
                    if (xCtrl.Page) {
                        if (xOldName)
                            xCtrl.Page.RemoveObjName(xOldName);
                        if (aValue)
                            xCtrl.Page.AddObjName(aValue, xCtrl);
                        super.SetValue(aValue, aUpdateBinding);
                        xCtrl.Page.ControlNameChanged(xCtrl, xOldName, aValue);
                    }
                    else {
                        super.SetValue(aValue, aUpdateBinding);
                    }
                    if (xCtrl.Cell && xCtrl.Cell.Layout && xCtrl.Cell.Layout !== xCtrl.Page) {
                        xCtrl.Cell.Layout.ControlNameChanged(xCtrl, xOldName, aValue);
                    }
                }
                else {
                    super.SetValue(aValue, aUpdateBinding);
                }
            }
        }
        Props.ObjectName = ObjectName;
        class DatasetSource extends Atozed.Props.String {
            _Inst;
            get Reference() {
                if (!this._Inst && this.HasText) {
                    this.Lock();
                    const xPage = this.Object.Page;
                    this._Inst = xPage.Data.ByName(this.Value);
                    if (!this._Inst)
                        throw Error('Dataset not found: ' + this.Value);
                }
                return this._Inst;
            }
        }
        Props.DatasetSource = DatasetSource;
        class Style extends Atozed.Props.String {
        }
        Props.Style = Style;
        class SizeQuad extends Atozed.Props.String {
        }
        Props.SizeQuad = SizeQuad;
        class BorderStyle extends Atozed.Props.String {
        }
        Props.BorderStyle = BorderStyle;
        class Markdown extends Atozed.Props.String {
            _Output = '';
            DefaultMarkdownFunc;
            DoUpdateFromData() {
                super.DoUpdateFromData();
                if (this.Binding)
                    return;
                const xLastRender = this._Output;
                this._Output = '';
                if (this.HasText) {
                    const xMD = new IntraWeb.Markdown(this.Object);
                    xMD.Encode = this.Encode;
                    xMD.DefaultHandlerFunc = this.DefaultMarkdownFunc;
                    this._Output = xMD.Process(this.Value);
                }
                if (this._Output !== xLastRender)
                    this.ValueChanged(false);
            }
            Output() {
                const xResult = this.Binding ? this.Value : this._Output;
                return xResult;
            }
            Encode(aText) { return aText; }
        }
        Props.Markdown = Markdown;
        class Text extends Markdown {
            Encode(aText) {
                return Atozed.HTML.Encode(aText);
            }
        }
        Props.Text = Text;
        class URL extends Markdown {
            Output() {
                return encodeURI(super.Output());
            }
        }
        Props.URL = URL;
        class HTML extends Atozed.Props.StringArray {
            Fragment = true;
            constructor(aObj, aDefault = [], aFragment = true) {
                super(aObj, aDefault);
                this.Fragment = aFragment;
            }
            GetDocument() {
                if (this.Fragment) {
                    return '<!DOCTYPE html>\n<html lang=\"en\">\n<head>\n  <meta charset=\"UTF-8\">\n</head>\n<body>\n'
                        + this.AsString + '\n</body>\n</html>';
                }
                else {
                    return this.AsString;
                }
            }
        }
        Props.HTML = HTML;
        class SortOrderProp extends Atozed.Props.Enum {
            constructor(aObj, aDefault = Atozed.Data.SortOrder.None) {
                super(aObj, Atozed.Data.SortOrder, aDefault);
            }
        }
        Props.SortOrderProp = SortOrderProp;
        let HAlign;
        (function (HAlign) {
            HAlign[HAlign["Default"] = 0] = "Default";
            HAlign[HAlign["Left"] = 1] = "Left";
            HAlign[HAlign["Center"] = 2] = "Center";
            HAlign[HAlign["Right"] = 3] = "Right";
        })(HAlign = Props.HAlign || (Props.HAlign = {}));
        class HAlignProp extends Atozed.Props.Enum {
            constructor(aObj, aDefault = HAlign.Default) {
                super(aObj, HAlign, aDefault, ['', 'left', 'center', 'right']);
            }
        }
        Props.HAlignProp = HAlignProp;
        let VAlign;
        (function (VAlign) {
            VAlign[VAlign["Default"] = 0] = "Default";
            VAlign[VAlign["Top"] = 1] = "Top";
            VAlign[VAlign["Middle"] = 2] = "Middle";
            VAlign[VAlign["Bottom"] = 3] = "Bottom";
        })(VAlign = Props.VAlign || (Props.VAlign = {}));
        class VAlignProp extends Atozed.Props.Enum {
            constructor(aObj, aDefault = VAlign.Default) {
                super(aObj, VAlign, aDefault, ['', 'top', 'middle', 'bottom']);
            }
        }
        Props.VAlignProp = VAlignProp;
        let Orientation;
        (function (Orientation) {
            Orientation[Orientation["Vertical"] = 0] = "Vertical";
            Orientation[Orientation["Horizontal"] = 1] = "Horizontal";
        })(Orientation = Props.Orientation || (Props.Orientation = {}));
        class OrientationProp extends Atozed.Props.Enum {
            constructor(aObj, aDefault = Orientation.Vertical) {
                super(aObj, Orientation, aDefault);
            }
            AsLayoutOrientation() {
                return this.Value === Orientation.Horizontal ? IntraWeb.LayoutOrientationEnum.Horizontal : IntraWeb.LayoutOrientationEnum.Vertical;
            }
        }
        Props.OrientationProp = OrientationProp;
        class Color extends Atozed.Props.String {
            ValidateValue(aValue) {
                aValue = super.ValidateValue(aValue);
                aValue = aValue.toLowerCase();
                if (aValue === '' || aValue === 'transparent') {
                    return '';
                }
                else if (aValue.startsWith('$') && (aValue.length === 7 || aValue.length === 9)) {
                    return aValue;
                }
                else if (aValue.startsWith('rgb') || aValue.startsWith('hls')) {
                    throw Error('Invalid color value: ' + aValue);
                }
                return aValue;
            }
            Output() {
                if (!this.HasText)
                    return null;
                return this.Value;
            }
        }
        Props.Color = Color;
        class Size extends Atozed.Props.String {
            ValidateValue(aValue) {
                aValue = super.ValidateValue(aValue);
                return aValue;
            }
            toString() {
                return IntraWeb.Renderer.SizeToDom(this.Value);
            }
        }
        Props.Size = Size;
    })(Props = IntraWeb.Props || (IntraWeb.Props = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Props.js.map