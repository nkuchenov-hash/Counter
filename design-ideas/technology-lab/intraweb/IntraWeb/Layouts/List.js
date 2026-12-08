"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class CellList extends IntraWeb.Cell {
            _DomListItem;
            get DomListItem() { return this._DomListItem; }
            CreateRoot() {
                this._DomListItem = IntraWeb.New.ListItem();
                this._DomListItem.appendChild(this.Control.Root);
                return this._DomListItem;
            }
        }
        Controls.CellList = CellList;
        class List extends IntraWeb.LayoutBase {
            ListType = new Controls.ListTypeProp(this);
            Reversed = new Atozed.Props.Boolean(this);
            StartAt = new Atozed.Props.Int(this);
            _List = null;
            CreateRoot() {
                if (this.ListType.Ordered) {
                    this._List = IntraWeb.New.OrderedList();
                }
                else {
                    this._List = IntraWeb.New.UnorderedList();
                }
                return this._List;
            }
            GetLayoutOrientation() { return IntraWeb.LayoutOrientationEnum.Vertical; }
            CreateCell(aCtrl) { return new CellList(aCtrl); }
            GetParams() { return [this.ListType]; }
            Render() {
                super.Render();
                this.SetAttribute('start', this.StartAt, this._List);
                this.SetAttribute('reversed', this.Reversed, this._List);
                this._List.style.listStyleType = this.ListType.Tag;
            }
        }
        Controls.List = List;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=List.js.map