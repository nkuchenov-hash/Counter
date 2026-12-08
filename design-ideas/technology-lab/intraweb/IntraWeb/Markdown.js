"use strict";
var IntraWeb;
(function (IntraWeb) {
    class Tag {
        Parent;
        Name = '';
        Params = null;
        constructor(aParent) {
            this.Parent = aParent;
        }
        get Data() {
            const xResult = this.Parts[0];
            if (xResult && (typeof xResult === 'string')) {
                return xResult;
            }
            return undefined;
        }
        Parts = new Array();
        Process(aDefaultHandlerFunc) {
            const xHandler = Markdown.GetHandler(this.Name);
            let xHandlerFunc = null;
            if (xHandler) {
                if (xHandler.AllowNestedTags === false && (this.Parts.length > 1 || typeof this.Parts[0] !== 'string')) {
                    throw Error('Nested tags are not permitted in ' + this.Name);
                }
                xHandlerFunc = xHandler.ProcessFunc;
            }
            else if (this.Name === '') {
                xHandlerFunc = aDefaultHandlerFunc;
            }
            if (!xHandlerFunc)
                throw Error('Unable to find handler for tag: ' + this.Name);
            return xHandlerFunc.call(undefined, this);
        }
        Process_All(aStringFunc, aEncodeHTML = true) {
            let xResult = '';
            for (let x of this.Parts) {
                if (typeof x === 'string') {
                    if (aStringFunc)
                        x = aStringFunc(x);
                    if (aEncodeHTML)
                        x = Atozed.HTML.Encode(x);
                    xResult += x;
                }
                else {
                    xResult += x.Process();
                }
            }
            return xResult;
        }
        Process_HtmlWrap(aHtmlTag) {
            return '<' + aHtmlTag + '>' + this.Process_All() + '</' + aHtmlTag + '>';
        }
    }
    IntraWeb.Tag = Tag;
    class TagHandler {
        Tag;
        IsInline = false;
        AllowNestedTags = true;
        MatchFunc;
        ProcessFunc;
    }
    IntraWeb.TagHandler = TagHandler;
    class Markdown {
        DefaultHandlerFunc = null;
        _Parent;
        _Input;
        _Idx = 0;
        _IdxPrev = 0;
        _Char = '';
        _CharNext = '';
        Encode(aText) { return Atozed.HTML.Encode(aText); }
        constructor(aParent) {
            this._Parent = aParent;
        }
        GetNext(aStopChars, aThrowIfNoMatch = false) {
            if (this._Idx >= this._Input.length) {
                this._Char = '';
                this._CharNext = '';
                return null;
            }
            let xIdx = Atozed.Stringer.ScanTill(this._Input, aStopChars, this._Idx);
            if (xIdx === -1) {
                if (aThrowIfNoMatch)
                    throw Error('No matching stop char found: ' + aStopChars);
                xIdx = this._Input.length;
            }
            return this.MoveTo(xIdx);
        }
        GetRest() { return this.MoveTo(-1); }
        MoveTo(aIdx) {
            this._Char = '';
            this._CharNext = '';
            this._IdxPrev = this._Idx;
            this._Idx = aIdx;
            let xResult = '';
            if (this._Idx === -1)
                this._Idx = this._Input.length;
            if (this._Idx - this._IdxPrev > 0) {
                xResult = this._Input.substring(this._IdxPrev, this._Idx);
            }
            if (this._Idx < this._Input.length) {
                this._Char = this._Input[this._Idx];
            }
            this._Idx++;
            if (this._Idx < this._Input.length) {
                this._CharNext = this._Input[this._Idx];
            }
            return xResult;
        }
        SkipNext(aChar) {
            if (this._CharNext === aChar) {
                this.MoveTo(this._Idx + 1);
                return true;
            }
            return false;
        }
        Process(aMarkdown) {
            this._Idx = 0;
            this._IdxPrev = 0;
            this._Char = '';
            this._CharNext = '';
            this._Input = aMarkdown;
            if (!aMarkdown)
                return '';
            const xOpenTags = new Array();
            let xResult = '';
            while (true) {
                const xText = this.GetNext('[]');
                const xChar = this._Char;
                if (xChar === '') {
                    if (xOpenTags.length)
                        throw Error('Unterminated tag found in:\r\n' + aMarkdown);
                    if (xText)
                        xResult += this.Encode(xText);
                    break;
                }
                else if (xChar === '[') {
                    if (xOpenTags.length) {
                        if (xText)
                            xOpenTags[xOpenTags.length - 1].Parts.push(xText);
                    }
                    else {
                        xResult += this.Encode(xText);
                    }
                    if (this.SkipNext(']')) {
                        xResult += '[]';
                    }
                    else {
                        xOpenTags.push(new Tag(this._Parent));
                    }
                }
                else if (xChar === ']') {
                    if (xOpenTags.length === 0) {
                        xResult += this.Encode(xText) + ']';
                    }
                    else {
                        const xTag = xOpenTags.pop();
                        if (!xTag)
                            throw Error('Tag not found.');
                        if (xText)
                            xTag.Parts.push(xText);
                        const xHead = xTag.Parts[0];
                        if (!xHead || !Atozed.TypeOf(xHead).IsString)
                            throw Error('No tag header found.');
                        const xNameAndDataParts = Atozed.Stringer.TwoSplit(xHead, ':');
                        xTag.Name = xNameAndDataParts[0];
                        if (xTag.Name.endsWith(')')) {
                            const xParts = Atozed.Stringer.TwoSplit(xTag.Name.slice(0, -1), '(');
                            xTag.Name = xParts[0];
                            if (Atozed.Stringer.HasText(xParts[1]))
                                xTag.Params = xParts[1];
                        }
                        xTag.Name = xTag.Name;
                        if (xNameAndDataParts[1] === undefined) {
                            const xHandler = Markdown.GetHandler(xTag.Name);
                            if (!xHandler)
                                throw Error('Unable to find handler for tag: ' + xTag.Name);
                            xTag.Parts[0] = '';
                            if (!xHandler.IsInline)
                                xTag.Parts[0] = this.GetRest();
                        }
                        else {
                            xTag.Parts[0] = xNameAndDataParts[1];
                        }
                        if (xOpenTags.length) {
                            xOpenTags[xOpenTags.length - 1].Parts.push(xTag);
                        }
                        else {
                            xResult += xTag.Process(this.DefaultHandlerFunc);
                        }
                    }
                }
                else {
                    throw Error('Unknown marker found: ' + xChar);
                }
            }
            return xResult;
        }
        static AddHandler(aName, aProcessFunc, aIsWildcard = false) {
            const xResult = new TagHandler();
            Markdown.Handlers.push(xResult);
            xResult.Tag = aName;
            aName = aName.toUpperCase();
            if (aIsWildcard) {
                xResult.MatchFunc = (aTagName) => aTagName.startsWith(aName);
            }
            else {
                xResult.MatchFunc = (aTagName) => aTagName === aName;
            }
            xResult.ProcessFunc = aProcessFunc;
            return xResult;
        }
        static GetHandler(aName) {
            const xName = aName.toUpperCase();
            for (const xHandler of Markdown.Handlers) {
                if (xHandler.MatchFunc(xName)) {
                    return xHandler;
                }
            }
            return null;
        }
        static Handlers = new Array();
        static _HandlersInitted = false;
        static InitTagHandlers() {
            Markdown._HandlersInitted = true;
            this.AddHandler('EOL', () => '<br>').IsInline = true;
            this.AddHandler('Left', () => '[', true).IsInline = true;
            this.AddHandler('Brackets', (aTag) => '[' + aTag.Process_All() + ']');
            this.AddHandler('Right', () => ']', true).IsInline = true;
            this.AddHandler('Space', (aTag) => {
                if (!aTag.Params)
                    return '&nbsp;';
                return "<span style='display: inline-block; width:" + IntraWeb.Renderer.SizeToDom(aTag.Params) + "'></span>";
            }).IsInline = true;
            this.AddHandler('Link', (aTag) => {
                const xHref = aTag.Params ? aTag.Params : aTag.Parts[0];
                return "<a href='" + xHref + "'>" + aTag.Data + "</a>";
            }).IsInline = true;
            this.AddHandler('b', (aTag) => aTag.Process_HtmlWrap('B'));
            this.AddHandler('bold', (aTag) => aTag.Process_HtmlWrap('B'));
            this.AddHandler('i', (aTag) => aTag.Process_HtmlWrap('I'));
            this.AddHandler('italic', (aTag) => aTag.Process_HtmlWrap('I'));
            this.AddHandler('em', (aTag) => aTag.Process_HtmlWrap('em'));
            this.AddHandler('strong', (aTag) => aTag.Process_HtmlWrap('strong'));
            this.AddHandler('mark', (aTag) => aTag.Process_HtmlWrap('mark'));
            this.AddHandler('sm', (aTag) => aTag.Process_HtmlWrap('small'));
            this.AddHandler('small', (aTag) => aTag.Process_HtmlWrap('small'));
            this.AddHandler('del', (aTag) => aTag.Process_HtmlWrap('del'));
            this.AddHandler('ins', (aTag) => aTag.Process_HtmlWrap('ins'));
            this.AddHandler('sub', (aTag) => aTag.Process_HtmlWrap('sub'));
            this.AddHandler('sup', (aTag) => aTag.Process_HtmlWrap('sup'));
            this.AddHandler('super', (aTag) => aTag.Process_HtmlWrap('sup'));
            this.AddHandler('OFF', (aTag) => aTag.Process_All(null, true));
            this.AddHandler('HTML', (aTag) => {
                let xResult = aTag.Process_All(null, false);
                if (aTag.Params)
                    xResult = "<span class='" + aTag.Params + "'>" + xResult + '</span>';
                return xResult;
            });
            this.AddHandler('=', (aTag) => {
                let xExpr = aTag.Name.slice(1);
                if (aTag.Params)
                    xExpr += '(' + aTag.Params + ')';
                if (aTag.Data)
                    xExpr += ':' + aTag.Data;
                const xBinding = Atozed.Binding.Expression.CreateBinding(aTag.Parent, xExpr);
                const xValue = xBinding.GetValueAsString();
                return xValue;
            }, true).IsInline = true;
        }
    }
    IntraWeb.Markdown = Markdown;
    Markdown.InitTagHandlers();
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Markdown.js.map