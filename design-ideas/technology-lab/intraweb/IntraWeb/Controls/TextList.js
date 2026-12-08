"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        let ListType;
        (function (ListType) {
            ListType[ListType["Disc"] = 0] = "Disc";
            ListType[ListType["Circle"] = 1] = "Circle";
            ListType[ListType["Square"] = 2] = "Square";
            ListType[ListType["None"] = 3] = "None";
            ListType[ListType["Armenian"] = 4] = "Armenian";
            ListType[ListType["Georgian"] = 5] = "Georgian";
            ListType[ListType["Hebrew"] = 6] = "Hebrew";
            ListType[ListType["Hiragana"] = 7] = "Hiragana";
            ListType[ListType["HiraganaIroha"] = 8] = "HiraganaIroha";
            ListType[ListType["Katakana"] = 9] = "Katakana";
            ListType[ListType["KatakanaIroha"] = 10] = "KatakanaIroha";
            ListType[ListType["CJK"] = 11] = "CJK";
            ListType[ListType["Num0"] = 12] = "Num0";
            ListType[ListType["Num00"] = 13] = "Num00";
            ListType[ListType["ABC"] = 14] = "ABC";
            ListType[ListType["AbcLower"] = 15] = "AbcLower";
            ListType[ListType["Greek"] = 16] = "Greek";
            ListType[ListType["GreekLower"] = 17] = "GreekLower";
            ListType[ListType["Roman"] = 18] = "Roman";
            ListType[ListType["RomanLower"] = 19] = "RomanLower";
        })(ListType = Controls.ListType || (Controls.ListType = {}));
        Controls.ListTypeValues = ['disc', 'circle', 'square', 'none', 'armenian', 'georgian', 'hebrew', 'hiragana', 'hiragana-iroha',
            'katakana', 'katakana-iroha', 'cjk-ideographic', 'decimal', 'decimal-leading-zero', 'upper-latin',
            'lower-latin', 'upper-greek', 'lower-greek', 'upper-roman', 'lower-roman'];
        class ListTypeProp extends Atozed.Props.Enum {
            constructor(aObj, aDefault = Atozed.Data.SortOrder.None) {
                super(aObj, ListType, ListType.Disc, Controls.ListTypeValues);
            }
            get Ordered() {
                return ![ListType.Disc, ListType.Circle, ListType.Square, ListType.None].includes(this.Value);
            }
        }
        Controls.ListTypeProp = ListTypeProp;
        class TextList extends IntraWeb.Control {
            Items = new Atozed.Props.StringArray(this);
            ListType = new ListTypeProp(this);
            Reversed = new Atozed.Props.Boolean(this);
            StartAt = new Atozed.Props.Int(this);
            Text = new IntraWeb.Props.Text(this);
            UseMarkdown = new Atozed.Props.Boolean(this, true);
            GetParams() { return [this.ListType, this.Text]; }
            _DivText = null;
            _List = null;
            CreateRoot() {
                const xSpan = IntraWeb.New.Span();
                this._DivText = IntraWeb.New.Div(xSpan);
                if (this.ListType.Ordered) {
                    this._List = IntraWeb.New.OrderedList(xSpan);
                }
                else {
                    this._List = IntraWeb.New.UnorderedList(xSpan);
                }
                return xSpan;
            }
            Render() {
                super.Render();
                this._DivText.innerHTML = this.Text.Output();
                this.SetAttribute('start', this.StartAt, this._List);
                this.SetAttribute('reversed', this.Reversed, this._List);
                this._List.style.listStyleType = this.ListType.Tag;
                if (this.DomChanged(this.Items)) {
                    this._List.replaceChildren();
                    const xMD = new IntraWeb.Markdown(this);
                    for (let xItem of this.Items.Value) {
                        if (this.UseMarkdown.Value)
                            xItem = xMD.Process(xItem);
                        IntraWeb.New.ListItem(this._List, xItem);
                    }
                }
            }
        }
        Controls.TextList = TextList;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=TextList.js.map