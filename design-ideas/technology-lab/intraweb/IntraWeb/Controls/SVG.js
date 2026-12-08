"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class SVG extends IntraWeb.Control {
            WhenClicked = new IntraWeb.DomEvent(this, 'click');
            WhenContextMenu = new IntraWeb.DomEvent(this, 'contextmenu');
            _SVG;
            get SVG() { return this._SVG; }
            CreateRoot() {
                const xDiv = IntraWeb.New.Div();
                this._SVG = IntraWeb.New.SVG(xDiv);
                this._SVG.style.width = '100%';
                this._SVG.style.height = '100%';
                return xDiv;
            }
            NewCircle() {
                const xResult = new SVG.Circle();
                this.Add(xResult);
                return xResult;
            }
            NewEllipse() {
                const xResult = new SVG.Ellipse();
                this.Add(xResult);
                return xResult;
            }
            NewLine() {
                const xResult = new SVG.Line();
                this.Add(xResult);
                return xResult;
            }
            NewPath() {
                const xResult = new SVG.Path();
                this.Add(xResult);
                return xResult;
            }
            NewPolyline() {
                const xResult = new SVG.Polyline();
                this.Add(xResult);
                return xResult;
            }
            NewPolygon() {
                const xResult = new SVG.Polygon();
                this.Add(xResult);
                return xResult;
            }
            NewRect() {
                const xResult = new SVG.Rect();
                this.Add(xResult);
                return xResult;
            }
            CircleElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'circle')); }
            EllipseElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'ellipse')); }
            LineElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'line')); }
            PathElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'path')); }
            PolylineElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'polyline')); }
            PolygonElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'polygon')); }
            RectElement() { return this._SVG.appendChild(document.createElementNS('http://www.w3.org/2000/svg', 'rect')); }
            Elements = new Array();
            Add(aElem) {
                this.Elements.push(aElem);
                this._SVG.appendChild(aElem.Root);
            }
            Remove(aElem) {
                const x = this.Elements.indexOf(aElem);
                if (x > -1) {
                    aElem.Root.remove();
                    this.Elements.splice(x, 1);
                }
            }
            FindElemFromEvent(a) {
                const xElem = document.elementFromPoint(a.clientX, a.clientY);
                if (xElem instanceof SVGGeometryElement) {
                    return this.Elements.find(q => q.Root === xElem);
                }
                return null;
            }
            PointFromEvent(a) {
                const xPoint = new DOMPoint(a.clientX, a.clientY);
                const xMatrix = this._SVG.getScreenCTM();
                if (!xMatrix)
                    throw Error('SVG screen matrix is not available.');
                return xPoint.matrixTransform(xMatrix.inverse());
            }
        }
        Controls.SVG = SVG;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        var SVG;
        (function (SVG) {
            class Element {
                Root;
                constructor(aRoot) {
                    this.Root = aRoot;
                }
            }
            SVG.Element = Element;
            class Graphics extends Element {
            }
            SVG.Graphics = Graphics;
            class Geometry extends Graphics {
            }
            SVG.Geometry = Geometry;
            class Circle extends Geometry {
                _Circle;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'circle'));
                    this._Circle = this.Root;
                }
                get Fill() { return this._Circle.getAttribute('fill'); }
                set Fill(aValue) { this._Circle.setAttribute('fill', aValue); }
                get StrokeColor() { return this._Circle.getAttribute('stroke'); }
                set StrokeColor(aValue) { this._Circle.setAttribute('stroke', aValue.toString()); }
                get Radius() { return this._Circle.getAttribute('r'); }
                set Radius(aValue) { this._Circle.setAttribute('r', aValue.toString()); }
                get X() { return this._Circle.getAttribute('cx'); }
                set X(aValue) { this._Circle.setAttribute('cx', aValue.toString()); }
                get Y() { return this._Circle.getAttribute('cy'); }
                set Y(aValue) { this._Circle.setAttribute('cy', aValue.toString()); }
            }
            SVG.Circle = Circle;
            class Ellipse extends Geometry {
                _Ellipse;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'ellipse'));
                    this._Ellipse = this.Root;
                }
            }
            SVG.Ellipse = Ellipse;
            class Line extends Geometry {
                _Line;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'line'));
                    this._Line = this.Root;
                }
                get Color() { return this._Line.getAttribute('stroke'); }
                set Color(aValue) { this._Line.setAttribute('stroke', aValue.toString()); }
                get X1() { return this._Line.getAttribute('x1'); }
                set X1(aValue) { this._Line.setAttribute('x1', aValue.toString()); }
                get X2() { return this._Line.getAttribute('x2'); }
                set X2(aValue) { this._Line.setAttribute('x2', aValue.toString()); }
                get Y1() { return this._Line.getAttribute('y1'); }
                set Y1(aValue) { this._Line.setAttribute('y1', aValue.toString()); }
                get Y2() { return this._Line.getAttribute('y2'); }
                set Y2(aValue) { this._Line.setAttribute('y2', aValue.toString()); }
                get Width() { return this._Line.getAttribute('stroke-width'); }
                set Width(aValue) { this._Line.setAttribute('stroke-width', aValue.toString()); }
            }
            SVG.Line = Line;
            class Path extends Geometry {
                _Path;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'path'));
                    this._Path = this.Root;
                }
            }
            SVG.Path = Path;
            class Polyline extends Geometry {
                _Polyline;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'polyline'));
                    this._Polyline = this.Root;
                }
            }
            SVG.Polyline = Polyline;
            class Polygon extends Geometry {
                _Polygon;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'polygon'));
                    this._Polygon = this.Root;
                }
            }
            SVG.Polygon = Polygon;
            class Rect extends Geometry {
                _Rect;
                constructor() {
                    super(document.createElementNS('http://www.w3.org/2000/svg', 'rect'));
                    this._Rect = this.Root;
                }
            }
            SVG.Rect = Rect;
        })(SVG = Controls.SVG || (Controls.SVG = {}));
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=SVG.js.map