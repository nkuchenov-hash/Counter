"use strict";
var IntraWeb;
(function (IntraWeb) {
    class New {
        static Audio(aParent) {
            const xResult = document.createElement('audio');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static DivDisplay(aParent, aDisplay) {
            const xResult = document.createElement('div');
            if (aParent)
                aParent.appendChild(xResult);
            if (aDisplay)
                xResult.style.display = aDisplay;
            return xResult;
        }
        static Div(aParent, aHTML) {
            const xResult = New.DivDisplay(aParent);
            if (aHTML)
                xResult.innerHTML = aHTML;
            return xResult;
        }
        static DivFlex(aParent) {
            const xResult = New.DivDisplay(aParent, 'flex');
            return xResult;
        }
        static Span(aParent, aHTML) {
            const xResult = document.createElement('span');
            if (aParent)
                aParent.appendChild(xResult);
            if (aHTML)
                xResult.innerHTML = aHTML;
            return xResult;
        }
        static Anchor(aParent, aText, aHREF = '#') {
            const xResult = document.createElement('a');
            if (aParent)
                aParent.appendChild(xResult);
            xResult.innerHTML = aText;
            xResult.href = aHREF;
            return xResult;
        }
        static BR(aParent) {
            const xResult = document.createElement('br');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Canvas(aParent) {
            const xResult = document.createElement('canvas');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static DataList(aParent) {
            const xResult = document.createElement('datalist');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Definition(aParent) {
            const xResult = document.createElement('dfn');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static DescrList(aParent) {
            const xResult = document.createElement('dl');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static DescrTitle(aParent) {
            const xResult = document.createElement('dt');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static DescrData(aParent) {
            const xResult = document.createElement('dd');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Details(aParent) {
            const xResult = document.createElement('details');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Dialog(aParent) {
            const xResult = document.createElement('dialog');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Fieldset(aParent) {
            const xResult = document.createElement('fieldset');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static HR(aParent) {
            const xResult = document.createElement('hr');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static IFrame(aParent) {
            const xResult = document.createElement('IFrame');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Image(aParent) {
            const xResult = document.createElement('img');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Legend(aParent) {
            const xResult = document.createElement('legend');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static ListItem(aParent, aHTML) {
            const xResult = document.createElement('li');
            if (aParent)
                aParent.appendChild(xResult);
            if (aHTML)
                xResult.innerHTML = aHTML;
            return xResult;
        }
        static OptGroup(aParent) {
            const xResult = document.createElement('optgroup');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static OrderedList(aParent) {
            const xResult = document.createElement('ol');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Progress(aParent) {
            const xResult = document.createElement('progress');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Select(aParent) {
            const xResult = document.createElement('select');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Style(aParent) {
            const xResult = document.createElement('style');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Summary(aParent) {
            const xResult = document.createElement('summary');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static SVG(aParent) {
            const xResult = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static SvgPolygon(aParent) {
            const xResult = document.createElementNS('http://www.w3.org/2000/svg', 'polygon');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Table(aParent) {
            const xResult = document.createElement('table');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        ;
        static TableBody(aParent) {
            const xResult = document.createElement('tbody');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        ;
        static TableHeadCell(aParent) {
            const xResult = document.createElement('th');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        ;
        static TableDataCell(aParent) {
            const xResult = document.createElement('td');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        ;
        static TableHead(aParent) {
            const xResult = document.createElement('thead');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        ;
        static TableRow(aParent) {
            const xResult = document.createElement('trow');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        ;
        static TextArea(aParent) {
            const xResult = document.createElement('textarea');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static UnorderedList(aParent) {
            const xResult = document.createElement('ul');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Paragraph(aParent) {
            const xResult = document.createElement('p');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Pre(aParent) {
            const xResult = document.createElement('pre');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Input(aType, aParent) {
            const xResult = document.createElement('input');
            if (aParent)
                aParent.appendChild(xResult);
            xResult.type = aType;
            return xResult;
        }
        static InputCheckBox(aParent) {
            const xResult = this.Input('checkbox');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static InputRadio(aParent) {
            const xResult = this.Input('radio');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static InputText(aParent) {
            const xResult = this.Input('text');
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Button(aParent, aText) {
            const xResult = document.createElement('button');
            if (aParent)
                aParent.appendChild(xResult);
            if (aText)
                xResult.textContent = aText;
            xResult.type = 'button';
            return xResult;
        }
        static Heading(aParent = null, aLevel = 3) {
            let xResult = undefined;
            if (aLevel === 1)
                xResult = document.createElement('h1');
            if (aLevel === 2)
                xResult = document.createElement('h2');
            if (aLevel === 3)
                xResult = document.createElement('h3');
            if (aLevel === 4)
                xResult = document.createElement('h4');
            if (aLevel === 5)
                xResult = document.createElement('h5');
            if (aLevel === 6)
                xResult = document.createElement('h6');
            if (!xResult)
                throw Error('Unknown heading level: ' + aLevel);
            if (aParent)
                aParent.appendChild(xResult);
            return xResult;
        }
        static Label(aParent, aFor) {
            const xResult = document.createElement('label');
            if (aParent)
                aParent.appendChild(xResult);
            if (aFor) {
                aFor.id = New.UniqueName('Label');
                xResult.htmlFor = aFor.id;
            }
            return xResult;
        }
        static Option(aParent, aText) {
            const xResult = document.createElement('option');
            if (aParent)
                aParent.appendChild(xResult);
            if (aText)
                xResult.text = aText;
            return xResult;
        }
        static _UniqueNameCounter = 0;
        static UniqueName(aPrefix = '') {
            New._UniqueNameCounter++;
            return 'Unique' + aPrefix + New._UniqueNameCounter;
        }
    }
    IntraWeb.New = New;
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=New.js.map