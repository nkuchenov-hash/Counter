"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Controls;
    (function (Controls) {
        class TreeListNodes extends Array {
            ParentNode;
            constructor(aParentNode) {
                super();
                this.ParentNode = aParentNode;
            }
            AddText(aText, aTag, aPos) {
                const xNode = this.ParentNode.Tree.CreateNode(aText, aTag);
                xNode.AddTo(this, aPos);
            }
            Add(aNode, aPos) {
                aNode.AddTo(this, aPos);
            }
        }
        Controls.TreeListNodes = TreeListNodes;
        class TreeListNode {
            Nodes;
            Tag;
            Tree;
            _Text;
            get Text() { return this._Text; }
            set Text(aValue) {
                this._Text = aValue;
                this.UpdateText();
            }
            _ChildrenDIV = null;
            _Details;
            RootDIV;
            HTMLElement = null;
            _ParentNodes;
            get ParentNodes() { return this._ParentNodes; }
            get ParentNode() {
                if (!this.ParentNodes)
                    return null;
                return this._ParentNodes.ParentNode;
            }
            UpdateText() {
                let xText = this.Tree.WhenGetNodeText.Call(this, this._Text);
                if (xText === undefined)
                    xText = this._Text;
                if (this.Tree.UseMarkdown.Value) {
                    const xMD = new IntraWeb.Markdown();
                    xText = xMD.Process(xText);
                }
                this.HTMLElement.innerHTML = xText;
            }
            constructor(aTree, aText, aTag, aElem) {
                this.Nodes = new TreeListNodes(this);
                this.Tree = aTree;
                this._Text = aText;
                this.Tag = aTag;
                this.RootDIV = IntraWeb.New.Div();
                if (!aElem) {
                    if (aTree.TaggedNodesAsLinks.Value && aTag !== undefined) {
                        aElem = IntraWeb.New.Anchor();
                    }
                    else {
                        aElem = IntraWeb.New.Span();
                        aElem.ondblclick = () => { this.Tree.WhenDoubleClicked.Call(this); };
                    }
                }
                aElem.onclick = () => { this.Tree.WhenClicked.Call(this); };
                this.RootDIV.appendChild(aElem);
                this.HTMLElement = aElem;
                this.UpdateText();
            }
            get Siblings() {
                if (this.ParentNode) {
                    return this.ParentNode.Nodes;
                }
                else {
                    return this.Tree.Nodes;
                }
            }
            ScrollIntoView() {
                this.HTMLElement.scrollIntoView({ behavior: 'smooth', block: 'nearest', inline: 'nearest' });
            }
            Expand() {
                if (this._Details)
                    this._Details.open = true;
            }
            Collapse() {
                if (this._Details)
                    this._Details.open = false;
            }
            get IsExpanded() {
                if (!this._Details)
                    return false;
                return this._Details.open;
            }
            Remove() {
                if (this.Tree.SelectedNode === this)
                    this.Tree.SelectedNode = null;
                let xArray = this.Tree.Nodes;
                if (this.ParentNode)
                    xArray = this.ParentNode.Nodes;
                const i = xArray.indexOf(this);
                if (i < 0)
                    return;
                xArray.splice(i, 1);
                this._ParentNodes = null;
                this.RootDIV.remove();
            }
            ExpandAncestors() {
                let xNode = this;
                while (xNode.ParentNode) {
                    xNode = xNode.ParentNode;
                    xNode.Expand();
                }
            }
            AddTo(aParentNodes, aPos) {
                let xInsertDOM;
                const xParentNode = aParentNodes.ParentNode;
                if (xParentNode) {
                    this._ParentNodes = xParentNode.Nodes;
                    if (!xParentNode._ChildrenDIV) {
                        xParentNode.RootDIV.replaceChildren();
                        xParentNode._Details = IntraWeb.New.Details();
                        xParentNode._Details.ontoggle = () => {
                            if (xParentNode._Details.open) {
                                xParentNode.Tree.WhenExpanded.Call(xParentNode);
                            }
                            else {
                                xParentNode.Tree.WhenCollapsed.Call(xParentNode);
                            }
                        };
                        xParentNode.RootDIV.appendChild(xParentNode._Details);
                        const xSummary = IntraWeb.New.Summary();
                        xSummary.appendChild(xParentNode.HTMLElement);
                        xParentNode._Details.appendChild(xSummary);
                        xParentNode._ChildrenDIV = IntraWeb.New.Div();
                        xParentNode._ChildrenDIV.style.marginLeft = '30px';
                        xParentNode._Details.appendChild(xParentNode._ChildrenDIV);
                    }
                    xInsertDOM = xParentNode._ChildrenDIV;
                }
                else {
                    this._ParentNodes = this.Tree.Nodes;
                    xInsertDOM = this.Tree.Root;
                }
                if (aPos === undefined) {
                    xInsertDOM.appendChild(this.RootDIV);
                    this._ParentNodes.push(this);
                }
                else {
                    if (aPos < 0)
                        aPos = this._ParentNodes.length + aPos;
                    xInsertDOM.insertBefore(this.RootDIV, xInsertDOM.children[aPos]);
                    this._ParentNodes.splice(aPos, 0, this);
                }
                if (xParentNode) {
                    xParentNode.UpdateText();
                }
            }
        }
        Controls.TreeListNode = TreeListNode;
        class TreeList extends IntraWeb.Control {
            Items = new Atozed.Props.StringArray(this);
            TaggedNodesAsLinks = new Atozed.Props.Boolean(this, true);
            UseMarkdown = new Atozed.Props.Boolean(this, true);
            WhenClicked = new IntraWeb.UpdateEvent(this);
            WhenDoubleClicked = new IntraWeb.UpdateEvent(this);
            WhenCollapsed = new IntraWeb.UpdateEvent(this);
            WhenExpanded = new IntraWeb.UpdateEvent(this);
            WhenCreateNodeElement = new IntraWeb.ControlEvent(this);
            WhenGetNodeText = new IntraWeb.ControlEvent(this);
            CreateRoot() { return IntraWeb.New.Div(); }
            static DesignGetIcon() { return '🌳'; }
            Nodes = new TreeListNodes();
            _SelectedNode = null;
            get SelectedNode() { return this._SelectedNode; }
            set SelectedNode(aNode) {
                if (this._SelectedNode) {
                    const s = this._SelectedNode.HTMLElement.style;
                    s.backgroundColor = '';
                    s.borderRadius = '';
                    s.padding = '';
                    s.boxShadow = '';
                }
                this._SelectedNode = aNode;
                if (aNode) {
                    const s = aNode.HTMLElement.style;
                    s.backgroundColor = 'color-mix(in srgb, currentColor 25%, transparent)';
                    s.borderRadius = '6px';
                    s.padding = '2px 6px';
                    s.boxShadow = 'inset 0 0 0 1px color-mix(in srgb, currentColor 40%, transparent)';
                    aNode.ScrollIntoView();
                }
            }
            CreateNode(aText, aTag, aElem) {
                if (!aElem) {
                    aElem = this.WhenCreateNodeElement.Call(aText, aTag);
                }
                return new TreeListNode(this, aText, aTag, aElem);
            }
            GetAllNodes(aParent) {
                let xNodes = this.Nodes;
                if (aParent)
                    xNodes = aParent.Nodes;
                const xResult = new TreeListNodes();
                for (const xNode of xNodes) {
                    xResult.push(xNode);
                    if (xNode.Nodes)
                        xResult.push(...this.GetAllNodes(xNode));
                }
                return xResult;
            }
            LoadItems() {
                this.Nodes.length = 0;
                this.Root.replaceChildren();
                let xParentNodes = this.Nodes;
                let xPrevNode = null;
                let xPrevIndent = 0;
                const xItems = this.Items.Value;
                for (let i = 0; i < xItems.length; i++) {
                    const xLine = xItems[i];
                    const xIndent = Math.floor(((xLine.length - xLine.trimStart().length) - xPrevIndent) / 2);
                    xPrevIndent = xLine.length - xLine.trimStart().length;
                    const xParts = xLine.split('|');
                    let xTag = undefined;
                    if (xParts[1] != undefined)
                        xTag = xParts[1].trim();
                    const xText = xParts[0].trim();
                    const xNode = this.CreateNode(xText, xTag);
                    if (xIndent === 1) {
                        xParentNodes = xPrevNode.Nodes;
                    }
                    else if (xIndent < 0) {
                        for (let j = 1; j <= -xIndent; j++) {
                            xParentNodes = xParentNodes.ParentNode.ParentNodes;
                        }
                    }
                    else if (xIndent !== 0) {
                        throw Error('Invalid indent in TreeList: ' + xIndent + '\n' + xLine.trim());
                    }
                    xParentNodes.Add(xNode);
                    xPrevNode = xNode;
                }
            }
            Render() {
                super.Render();
                if (this.DomChanged(this.Items)) {
                    this.LoadItems();
                }
                else {
                }
            }
        }
        Controls.TreeList = TreeList;
    })(Controls = IntraWeb.Controls || (IntraWeb.Controls = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=TreeList.js.map